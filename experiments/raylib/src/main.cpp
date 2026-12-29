#include "renderer.hpp"
#define GLFW_INCLUDE_NONE
#include <GLFW/glfw3.h>
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <stdexcept>
#include <string_view>
#include <sys/resource.h>
namespace fs=std::filesystem;
namespace {
struct Args{fs::path data,shaders,palette,out;std::string mode="preview";bool headless=false;int width=1920,height=1080,n=96,warmup=12,rate=24;};
Args parse(int argc,char** argv){
    Args a;
    for(int i=1;i<argc;++i){
        std::string_view k=argv[i];
        auto next=[&](){if(++i>=argc)throw std::runtime_error(std::string("missing value: ")+std::string(k));return std::string(argv[i]);};
        if(k=="--assets")a.data=next();else if(k=="--shaders")a.shaders=next();else if(k=="--palette")a.palette=next();else if(k=="--out")a.out=next();else if(k=="--mode")a.mode=next();
        else if(k=="--size"){auto v=next();if(std::sscanf(v.c_str(),"%dx%d",&a.width,&a.height)!=2)throw std::runtime_error("expected WIDTHxHEIGHT");}
        else if(k=="--samples")a.n=std::stoi(next());else if(k=="--warmup")a.warmup=std::stoi(next());else if(k=="--rate")a.rate=std::stoi(next());
        else if(k=="--headless")a.headless=true;else throw std::runtime_error("unknown option: "+std::string(k));
    }
    if(a.width<160||a.width>3840||a.height<90||a.height>2160||a.width*9!=a.height*16)throw std::runtime_error("size must be 16:9 at most 3840x2160");
    if(a.n<5||a.n>10000||a.warmup<1||a.warmup>200||a.rate<1||a.rate>60)throw std::runtime_error("invalid sample settings");
    if(a.mode!="capture"&&a.mode!="bench"&&a.mode!="preview"&&a.mode!="record"&&a.mode!="test")throw std::runtime_error("unknown mode");
    if(a.mode!="preview"&&a.mode!="test"&&a.out.empty())throw std::runtime_error("output directory required");
    if(!a.out.empty())fs::create_directories(a.out);
    return a;
}
void test(){
    auto check=[](bool pass,const char* why){if(!pass)throw std::runtime_error(why);};
    auto charge=Frame::at(2.4f),fire=Frame::at(2.56f),latch=Frame::at(4.5f),back=Frame::at(5.35f),home=Frame::at(5.66f);
    check(charge.inBody&&!fire.inBody,"physical release");
    check(std::abs(latch.shard.x-2.54f)<.001f&&latch.latch>.999f,"weld endpoint");
    check(back.shard.x<latch.shard.x&&back.shard.x>-5.31f,"return");
    check(home.inBody&&home.recall>.999f,"torso restoration");
    check(Frame::at(3.43f).mantisArm>.999f&&Frame::at(3.6f).mantisSlash>.99f,"readable telegraph before strike");
    check(Frame::at(1.f).camera==0&&Frame::at(2.f).camera>.69f&&Frame::at(8.f).camera==0,"camera route");
    for(int i=0;i<481;++i)check(std::isfinite(Frame::at(float(i)/60).shard.x),"bounded simulation");
    std::cout<<"study timeline: 7 checks passed\n";
}
void png(const fs::path& path){Image snap=LoadImageFromScreen();if(!IsImageValid(snap))throw std::runtime_error("cannot read rendered framebuffer");
    bool ok=ExportImage(snap,path.c_str());UnloadImage(snap);if(!ok)throw std::runtime_error("cannot write capture: "+path.string());}
double quant(std::vector<double> sorted,double frac){std::sort(sorted.begin(),sorted.end());return sorted[std::max<size_t>(1,std::ceil(frac*sorted.size()))-1];}
struct Window {
    Window(const Args& a){
        if(a.headless){glfwInitHint(GLFW_PLATFORM,GLFW_PLATFORM_NULL);SetConfigFlags(FLAG_WINDOW_HIDDEN);}
        InitWindow(a.width,a.height,"GLAZIER / Winter Garden — optical study");if(!IsWindowReady())throw std::runtime_error("failed to open graphics context");
        SetExitKey(KEY_ESCAPE);
    }
    ~Window(){CloseWindow();}
};
}
int main(int argc,char** argv)try {
    const auto a=parse(argc,argv);if(a.mode=="test"){test();return 0;}
    Window window(a);
    const auto finish=reinterpret_cast<void(*)()>(glfwGetProcAddress("glFinish"));
    const auto stringGL=reinterpret_cast<const unsigned char*(*)(unsigned)>(glfwGetProcAddress("glGetString"));
    if(!finish||!stringGL)throw std::runtime_error("missing GL functions");
    std::cout<<"OpenGL renderer: "<<stringGL(0x1F01)<<" / "<<stringGL(0x1F02)<<"\n";
    const auto pal=loadPalette(a.palette);
    const auto stage=Kit::load(a.data/"greenhouse.ggm",pal),hero=Kit::load(a.data/"hero.ggm",pal),mantis=Kit::load(a.data/"mantis.ggm",pal),shard=Kit::load(a.data/"shard.ggm",pal);
    std::cout<<"stage/hero/mantis/shard triangles: "<<stage.triangles<<"/"<<hero.triangles<<"/"<<mantis.triangles<<"/"<<shard.triangles<<"\n";
    if(GetRenderWidth()!=a.width||GetRenderHeight()!=a.height)throw std::runtime_error("drawable mismatch; use exact framebuffer size for comparison");
    Renderer renderer(a.shaders,a.width,a.height);
    auto draw=[&](float t){BeginDrawing();renderer.draw(stage,hero,mantis,shard,Frame::at(t));EndDrawing();};
    if(a.mode=="preview"){
        SetTargetFPS(60);double start=GetTime();do{draw(std::fmod(GetTime()-start,8.));}while(!WindowShouldClose());
    }else if(a.mode=="capture"){
        for(auto [name,t]:{std::pair{"rest",.6f},{"slash",3.6f},{"weld",4.5f},{"break",6.7f}}){draw(t);finish();png(a.out/(std::string(name)+".png"));}
    }else if(a.mode=="record"){
        for(int i=0;i<a.rate*8;++i){draw(float(i)/a.rate);char name[48];std::snprintf(name,sizeof(name),"frame-%04d.png",i);png(a.out/name);}
    }else if(a.mode=="bench"){
        std::ofstream out(a.out/"timings.csv"),summary(a.out/"summary.txt");
        if(!out||!summary)throw std::runtime_error("cannot open benchmark output");
        out<<"scene,sample,scenario_seconds,frame_ms\n";
        summary<<"renderer="<<stringGL(0x1F01)<<"\nversion="<<stringGL(0x1F02)<<"\nsize="<<a.width<<"x"<<a.height<<"\n"
          <<"samples_per_phase="<<a.n<<"\nwarmup_per_phase="<<a.warmup<<"\nvsync=off; sync=glFinish; transient capture overhead excluded\n";
        summary<<"stage_hero_mantis_shard_triangles="<<stage.triangles<<','<<hero.triangles<<','<<mantis.triangles<<','<<shard.triangles<<"\n";
        for(auto [name,range]:{std::pair{"calm",std::array{.05f,.97f}},{"play",std::array{1.01f,5.98f}},{"stress",std::array{6.06f,7.06f}}}){
            std::vector<double> times;times.reserve(a.n);
            for(int i=-a.warmup;i<a.n;++i){const int n=i<0?a.warmup:a.n;const int idx=i<0?i+a.warmup:i;float t=range[0]+(range[1]-range[0])*idx/std::max(n-1,1);
                const auto begin=std::chrono::steady_clock::now();draw(t);finish();const auto end=std::chrono::steady_clock::now();
                const double elapsed=std::chrono::duration<double,std::milli>(end-begin).count();if(i>=0){times.push_back(elapsed);out<<name<<','<<i<<','<<t<<','<<elapsed<<'\n';}}
            summary<<std::fixed<<std::setprecision(3)<<name<<"_ms p50="<<quant(times,.50)<<" p95="<<quant(times,.95)<<" p99="<<quant(times,.99)<<" max="<<*std::max_element(times.begin(),times.end())<<"\n";
            summary.flush();
        }
        rusage ru{};if(!getrusage(RUSAGE_SELF,&ru))summary<<"peak_RSS_KiB="<<ru.ru_maxrss<<"\n";
    }
    return 0;
} catch(const std::exception& e){std::cerr<<"glazier-study: "<<e.what()<<'\n';return 1;}
