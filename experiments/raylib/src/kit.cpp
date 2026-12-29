#include "kit.hpp"
#include <algorithm>
#include <bit>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <limits>
#include <sstream>
#include <stdexcept>
#include <utility>
static_assert(std::endian::native==std::endian::little);
Primitive::Primitive(Primitive&& rhs) noexcept: mesh(std::exchange(rhs.mesh,Mesh{})),optical(rhs.optical),center(rhs.center) {}
Primitive::~Primitive() {if (mesh.vboId) UnloadMesh(mesh);else {MemFree(mesh.vertices);MemFree(mesh.normals);MemFree(mesh.colors);MemFree(mesh.indices);}}
namespace {
struct Reader {
    std::ifstream in;
    size_t left;
    explicit Reader(const std::filesystem::path& path):in(path,std::ios::binary),left(std::filesystem::file_size(path)) { if(!in || left>128u*1024*1024)throw std::runtime_error("bad kit "+path.string()); }
    void bytes(void* to,size_t n){if(n>left || !in.read(static_cast<char*>(to),static_cast<std::streamsize>(n)))throw std::runtime_error("truncated GGM");left-=n;}
    template<class T>T get(){T value;bytes(&value,sizeof value);return value;}
    float number(){float f=get<float>();if(!std::isfinite(f) || std::abs(f)>100000.f)throw std::runtime_error("invalid GGM float");return f;}
    std::string name(){auto n=get<uint16_t>();if(n>256)throw std::runtime_error("bad GGM name");std::string s(n,' ');bytes(s.data(),n);return s;}
};
template<class T>T* alloc(size_t n) {auto* p=static_cast<T*>(MemAlloc(n*sizeof(T)));if(!p)throw std::bad_alloc();return p;}
}
Palette loadPalette(const std::filesystem::path& file) {
    std::ifstream in(file);if(!in)throw std::runtime_error("missing study palette; run run.py");
    Palette p;
    std::string id;Optical o;
    while(in>>id>>o.tint.x>>o.tint.y>>o.tint.z>>o.metal>>o.roughness>>o.emission>>o.family) p.emplace(id,o);
    if(!in.eof()||p.empty())throw std::runtime_error("malformed study palette");
    return p;
}
Kit Kit::load(const std::filesystem::path& path,const Palette& palette) {
    Reader in(path);char magic[4];in.bytes(magic,4);if(std::string_view(magic,4)!="GGM1")throw std::runtime_error("wrong GGM version");
    Kit kit;const auto nn=in.get<uint32_t>();if(nn>4096)throw std::runtime_error("too many nodes");kit.nodes.reserve(nn);
    for(uint32_t n=0;n<nn;++n) {
        auto& node=kit.nodes.emplace_back();node.name=in.name();node.parent=in.get<int32_t>();if(node.parent<-1||node.parent>=static_cast<int>(n))throw std::runtime_error("non-topological nodes");
        node.pivot={in.number(),in.number(),in.number()};auto count=in.get<uint32_t>();if(count>4096)throw std::runtime_error("too many surfaces");node.pieces.reserve(count);
        for(uint32_t p=0;p<count;++p) {
            auto material=in.name(); auto it=palette.find(material);if(it==palette.end())throw std::runtime_error("unmapped common material: "+material);
            const auto v=in.get<uint32_t>(),i=in.get<uint32_t>();if(v==0||v>65535||i==0||i>4000000||i%3||size_t(v)*40+size_t(i)*2>in.left)throw std::runtime_error("invalid indexed GGM surface");
            auto& part=node.pieces.emplace_back();part.optical=it->second;auto& m=part.mesh;m.vertexCount=static_cast<int>(v);m.triangleCount=static_cast<int>(i/3);
            m.vertices=alloc<float>(3*v);m.normals=alloc<float>(3*v);m.colors=alloc<unsigned char>(4*v);m.indices=alloc<uint16_t>(i);
            Vector3 lo{1e6f,1e6f,1e6f},hi{-1e6f,-1e6f,-1e6f};
            for(uint32_t j=0;j<v;++j){float* xyz=m.vertices+j*3;for(int a=0;a<3;++a)xyz[a]=in.number();
                lo={std::min(lo.x,xyz[0]),std::min(lo.y,xyz[1]),std::min(lo.z,xyz[2])};hi={std::max(hi.x,xyz[0]),std::max(hi.y,xyz[1]),std::max(hi.z,xyz[2])};
                for(int a=0;a<3;++a)m.normals[j*3+a]=in.number();
                for(int a=0;a<4;++a)m.colors[j*4+a]=static_cast<unsigned char>(std::lround(255*std::clamp(in.number(),0.f,1.f)));
            }
            part.center={(hi.x+lo.x)*.5f,(hi.y+lo.y)*.5f,(hi.z+lo.z)*.5f};
            in.bytes(m.indices,i*2);for(uint32_t j=0;j<i;++j)if(m.indices[j]>=v)throw std::runtime_error("GGM index out of bounds");
            UploadMesh(&m,false);if(!m.vboId)throw std::runtime_error("mesh upload failed");kit.triangles+=i/3;
        }
    }
    if(in.left!=0)throw std::runtime_error("trailing GGM data");
    return kit;
}
