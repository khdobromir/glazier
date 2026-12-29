#pragma once
#include "kit.hpp"
#include <array>
struct Frame {
    float t{},camera{},heroPose{},mantisArm{},mantisSlash{},latch{},release{},recall{},burst{};
    Vector3 shard{};
    bool inBody{};
    static Frame at(float);
};
class Renderer {
public:
    Renderer(const std::filesystem::path& shaderDir, int w,int h);
    ~Renderer();
    Renderer(const Renderer&)=delete;
    void draw(const Kit& stage,const Kit& hero,const Kit& mantis,const Kit& shard,const Frame& f);
private:
    struct Item{const Primitive* primitive;Matrix transform;float z;};
    Shader sky{},cast{};Material mat{};RenderTexture2D skyRT{},farRT{};int w{},h{};
    struct {int skyT,skyCam,skySize,castT,castSize,torch,tint,optics;} u{};
    std::vector<Item> distant,near;
    std::vector<Matrix> transforms;
    void emit(const Kit&,Matrix root,int actor,const Frame&);
    void batch(std::vector<Item>&,Texture2D, Camera3D);
    void copyTarget(Texture2D)const;
};
