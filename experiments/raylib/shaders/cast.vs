#version 330
in vec3 vertexPosition;
in vec3 vertexNormal;
in vec4 vertexColor;
uniform mat4 mvp;
uniform mat4 matModel;
uniform mat4 matNormal;
out vec3 P;
out vec3 N;
out vec4 pigment;
void main(){
    gl_Position=mvp*vec4(vertexPosition,1);
    P=(matModel*vec4(vertexPosition,1)).xyz;
    N=mat3(matNormal)*vertexNormal;
    pigment=vertexColor;
}
