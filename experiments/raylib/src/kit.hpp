#pragma once
#include <raylib.h>
#include <filesystem>
#include <map>
#include <string>
#include <vector>

struct Optical {
    Vector3 tint{}; // Author's sRGB base, matching the art kit.
    float metal{}, roughness{.3f}, emission{}, family{};
};
using Palette = std::map<std::string,Optical,std::less<>>;

struct Primitive {
    Mesh mesh{};
    Optical optical{};
    Vector3 center{};
    Primitive()=default;
    Primitive(Primitive const&)=delete;
    Primitive& operator=(Primitive const&)=delete;
    Primitive(Primitive&&) noexcept;
    Primitive& operator=(Primitive&&)=delete;
    ~Primitive();
};
struct Node {
    std::string name;
    int parent{-1};
    Vector3 pivot{};
    std::vector<Primitive> pieces;
};
struct Kit {
    std::vector<Node> nodes;
    size_t triangles{};
    static Kit load(const std::filesystem::path&, const Palette&);
};
Palette loadPalette(const std::filesystem::path&);
