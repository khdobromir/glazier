#include "renderer.hpp"
#include <raymath.h>
#include <rlgl.h>
#include <algorithm>
#include <cmath>
#include <stdexcept>
namespace {
float ease(float x){x=std::clamp(x,0.f,1.f);return x*x*(3.f-2.f*x);}
float ramp(float t,float a,float b){return ease((t-a)/(b-a));}
float mixScalar(float a,float b,float x){return a+(b-a)*x;}
float envelope(float t,float a,float b,float c,float d){return ramp(t,a,b)*(1.f-ramp(t,c,d));}
Matrix offset(Vector3 v){return MatrixTranslate(v.x,v.y,v.z);}
float heroJoint(std::string_view s,float p,float t){
    // Feet stay locked to the plane. Compression and follow-through happen
    // above fixed pelvis/leg pivots, not by scaling a complete silhouette.
    float idle=std::sin(t*3.1f)*.018f;
    if(s=="chest")return idle+p*-.25f;
    if(s=="head")return -idle*.8f+p*.17f;
    if(s=="shoulder_R")return -idle+p*.45f;
    if(s=="elbow_R")return idle+p*-.39f;
    if(s=="hand_R")return p*.13f;
    if(s=="shoulder_L")return p*-.32f;
    if(s=="elbow_L")return p*.43f;
    return 0.f;
}
float mantisJoint(std::string_view s,const Frame& f){
    const float a=f.mantisArm,b=f.mantisSlash,idle=std::sin(f.t*2.7f)*.021f;
    if(s=="head")return idle+.16f*a-.16f*b;
    if(s=="abdomen")return -idle*.8f-.085f*a+.10f*b;
    if(s=="upper_R")return idle-1.10f*a+1.23f*b;
    if(s=="claw_R")return -.27f*a-1.01f*b;
    if(s=="upper_L")return -idle-.59f*a+.67f*b;
    if(s=="claw_L")return -.17f*a-.60f*b;
    return 0.f;
}
}
Frame Frame::at(float t){
    Frame f{};f.t=std::clamp(t,0.f,8.f);t=f.t;
    f.camera=.7f*ramp(t,1,2)*(1.f-ramp(t,6,8));
    f.heroPose=-.58f*envelope(t,1.98f,2.4f,2.43f,2.52f)+envelope(t,2.41f,2.60f,2.66f,2.96f);
    f.mantisArm=envelope(t,3,3.43f,3.48f,3.62f);
    f.mantisSlash=envelope(t,3.47f,3.6f,3.71f,4.02f);
    f.release=std::clamp((t-2.55f)/1.45f,0.f,1.f);f.latch=envelope(t,3.96f,4.03f,5.08f,5.15f);
    f.recall=ramp(t,5.08f,5.64f);f.inBody=t<2.55f||t>=5.64f;
    const float s=f.release,r=f.recall;
    f.shard={mixScalar(mixScalar(-5.18f,2.54f,s),-5.31f,r),mixScalar(mixScalar(3.92f,3.12f,s)+.98f*4.f*s*(1.f-s),3.94f,r),.27f};
    f.burst=std::clamp((t-6.f)/2.f,0.f,1.f);
    return f;
}
Renderer::Renderer(const std::filesystem::path& dir,int width,int height):w(width),h(height){
    auto shaderFile=[&](const char* n){return (dir/n).string();};
    sky=LoadShader(nullptr,shaderFile("sky.fs").c_str());cast=LoadShader(shaderFile("cast.vs").c_str(),shaderFile("cast.fs").c_str());
    if(!IsShaderValid(sky)||!IsShaderValid(cast)||sky.id==rlGetShaderIdDefault()||cast.id==rlGetShaderIdDefault())throw std::runtime_error("GLSL program compilation failed");
    auto loc=[](Shader s,const char* n){int i=GetShaderLocation(s,n);if(i<0)throw std::runtime_error(std::string("missing shader uniform ")+n);return i;};
    u={loc(sky,"time"),loc(sky,"cameraX"),loc(sky,"viewport"),loc(cast,"time"),loc(cast,"viewport"),loc(cast,"torch"),loc(cast,"tint"),loc(cast,"optics")};
    cast.locs[SHADER_LOC_MATRIX_MODEL]=loc(cast,"matModel");cast.locs[SHADER_LOC_MATRIX_NORMAL]=loc(cast,"matNormal");
    skyRT=LoadRenderTexture(w,h);farRT=LoadRenderTexture(w,h);
    if(!IsRenderTextureValid(skyRT)||!IsRenderTextureValid(farRT))throw std::runtime_error("FBO allocation failed");
    SetTextureFilter(skyRT.texture,TEXTURE_FILTER_BILINEAR);SetTextureFilter(farRT.texture,TEXTURE_FILTER_BILINEAR);
    mat=LoadMaterialDefault();mat.shader=cast;Vector2 size{float(w),float(h)};
    SetShaderValue(sky,u.skySize,&size,SHADER_UNIFORM_VEC2);SetShaderValue(cast,u.castSize,&size,SHADER_UNIFORM_VEC2);
}
Renderer::~Renderer(){
    // The shader and sampled FBO textures are borrowed by the material.
    MemFree(mat.maps);UnloadShader(cast);UnloadShader(sky);UnloadRenderTexture(farRT);UnloadRenderTexture(skyRT);
}
void Renderer::emit(const Kit& k,Matrix root,int actor,const Frame& f){
    transforms.resize(k.nodes.size());
    for(size_t i=0;i<k.nodes.size();++i){
        const auto& n=k.nodes[i];float angle=0;
        if(actor==1)angle=heroJoint(n.name,f.heroPose,f.t);
        if(actor==2)angle=mantisJoint(n.name,f);
        Matrix local=MatrixMultiply(MatrixRotateZ(angle),offset(n.pivot));
        transforms[i]=MatrixMultiply(local,n.parent<0?root:transforms[n.parent]);
        if(actor==1 && n.name=="plate_0" && !f.inBody)continue;
        for(auto& p:n.pieces){
            auto center=Vector3Transform(p.center,transforms[i]);
            auto& target=actor==0 && (n.name.starts_with("far_")||n.name.starts_with("mid_")||center.z<-2.4f)?distant:near;
            target.push_back({&p,transforms[i],center.z});
        }
    }
}
void Renderer::copyTarget(Texture2D tex)const {
    DrawTexturePro(tex,{0,0,float(w),-float(h)},{0,0,float(w),float(h)},{0,0},0,WHITE);
}
void Renderer::batch(std::vector<Item>& items,Texture2D back,Camera3D cam){
    auto glass=[](auto& item){return item.primitive->optical.family==2.f;};
    // Opaque first, back-to-front surfaces next; each cohort is separately
    // depth tested. Stable tie order avoids flicker on neighboring pieces.
    std::stable_sort(items.begin(),items.end(),[&](const Item&a,const Item&b){
        if(glass(a)!=glass(b))return !glass(a);
        return (glass(a)?a.z<b.z:a.z>b.z);
    });
    mat.maps[MATERIAL_MAP_DIFFUSE].texture=back;
    BeginMode3D(cam);
    bool write=true;
    for(const auto& item:items) {
        const auto& p=*item.primitive;const auto& opt=p.optical;
        if(write && glass(item)){rlDisableDepthMask();write=false;}
        Vector4 packed{opt.metal,opt.roughness,opt.emission,opt.family};
        SetShaderValue(cast,u.tint,&opt.tint,SHADER_UNIFORM_VEC3);SetShaderValue(cast,u.optics,&packed,SHADER_UNIFORM_VEC4);
        DrawMesh(p.mesh,mat,item.transform);
    }
    rlEnableDepthMask();EndMode3D();
}
void Renderer::draw(const Kit& stage,const Kit& hero,const Kit& mantis,const Kit& shard,const Frame& f) {
    near.clear();distant.clear();emit(stage,MatrixIdentity(),0,f);
    emit(hero,MatrixTranslate(-5.4f,3,.12f),1,f);
    emit(mantis,MatrixTranslate(6.2f,3,.14f),2,f);
    auto placeShard=[&](float scale,float angle,Vector3 position){emit(shard,MatrixMultiply(MatrixMultiply(MatrixScale(scale,scale,scale),MatrixRotateZ(angle)),offset(position)),3,f);};
    // Existing free plate stays observable while a different numbered plate fires.
    placeShard(.76f,.07f*std::sin(1.7f*f.t),{0,3.22f+.055f*std::sin(f.t*2.8f),.1f});
    if(!f.inBody)placeShard(.57f,.36f*(1.f-f.latch)*std::sin(f.release*5.f)*(1.f-f.recall),f.shard);
    if(f.t>=6.f){
        float age=f.t-6.f;
        for(int i=0;i<64;++i){
            float a=float(i)*2.399963f,r=.9f+float((i*33)%97)*.032f;
            float dx=std::cos(a)*r,dy=2.1f+.8f*r+1.5f*std::sin(a);
            float scale=(.027f+float(i%7)*.0065f)*(1.f-ramp(age,1.0f,1.96f));
            if(scale>.002f)placeShard(scale,a+age*(2.f+float(i%8)),{3.f+dx*age,3.02f+dy*age-3.1f*age*age,.29f+.12f*std::sin(7*a)});
        }
    }
    Camera3D cam{{f.camera,5.625f,18},{f.camera,5.625f,0},{0,1,0},11.25f,CAMERA_ORTHOGRAPHIC};
    Camera3D deep=cam;deep.position.x=deep.target.x=f.camera*.62f;
    SetShaderValue(sky,u.skyT,&f.t,SHADER_UNIFORM_FLOAT);SetShaderValue(sky,u.skyCam,&f.camera,SHADER_UNIFORM_FLOAT);
    SetShaderValue(cast,u.castT,&f.t,SHADER_UNIFORM_FLOAT);
    Vector3 fire{-5.4f,3.81f,.15f};SetShaderValue(cast,u.torch,&fire,SHADER_UNIFORM_VEC3);
    BeginTextureMode(skyRT);ClearBackground(BLACK);BeginShaderMode(sky);DrawRectangle(0,0,w,h,WHITE);EndShaderMode();EndTextureMode();
    BeginTextureMode(farRT);ClearBackground(BLACK);copyTarget(skyRT.texture);batch(distant,skyRT.texture,deep);EndTextureMode();
    ClearBackground(BLACK);copyTarget(farRT.texture);batch(near,farRT.texture,cam);
}
