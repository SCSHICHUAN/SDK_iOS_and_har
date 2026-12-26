//
// created by stan 2026-11-18
// render.cpp — 整帧：清屏 / 相机 / 灯 / MVP / Model::Draw
// 引入 RendererData；灯光 uniform / 灯立方体绘制也在这里（不再塞进 Data）
//

#include "render.h"

#include "gl_platform.h"

#include <algorithm>
#include <cmath>
#include <string>

#include <glm/gtc/matrix_transform.hpp>

namespace {

void applyLightingUniforms(RendererData& data, const glm::vec3& lightPos,
                           const glm::vec3& lampColor) {
  data.shader.setVec3("viewPos", data.camera.Position);
  data.shader.setFloat("material.shininess", 32.0f);

  // 太阳（平行光）：强度可调（dirLightIntensity，默认 1）
  data.shader.setVec3("dirLight.direction", -0.2f, -1.0f, -0.3f);
  if (data.dirLightEnabled) {
    const float s = data.dirLightIntensity;
    data.shader.setVec3("dirLight.ambient", 0.48f * s, 0.48f * s, 0.48f * s);
    data.shader.setVec3("dirLight.diffuse", 1.2f * s, 1.2f * s, 1.15f * s);
    data.shader.setVec3("dirLight.specular", 0.65f * s, 0.65f * s, 0.6f * s);
  } else {
    data.shader.setVec3("dirLight.ambient", 0.0f, 0.0f, 0.0f);
    data.shader.setVec3("dirLight.diffuse", 0.0f, 0.0f, 0.0f);
    data.shader.setVec3("dirLight.specular", 0.0f, 0.0f, 0.0f);
  }

  for (int i = 0; i < 3; ++i) {
    const std::string base = "pointLights[" + std::to_string(i) + "]";
    data.shader.setVec3(base + ".position", 0.0f, 0.0f, 0.0f);
    data.shader.setVec3(base + ".ambient", 0.0f, 0.0f, 0.0f);
    data.shader.setVec3(base + ".diffuse", 0.0f, 0.0f, 0.0f);
    data.shader.setVec3(base + ".specular", 0.0f, 0.0f, 0.0f);
    data.shader.setFloat(base + ".constant", 1.0f);
    data.shader.setFloat(base + ".linear", 0.0f);
    data.shader.setFloat(base + ".quadratic", 0.0f);
  }

  // 点光源「灯」：再压一档，色卡和强度仍生效；关则清零
  if (data.pointLightEnabled) {
    const float s = data.pointLightIntensity;
    const glm::vec3 diffuseColor = lampColor * (0.85f * s);
    const glm::vec3 ambientColor = lampColor * (0.05f * s);
    data.shader.setVec3("pointLights[3].position", lightPos);
    data.shader.setVec3("pointLights[3].ambient", ambientColor);
    data.shader.setVec3("pointLights[3].diffuse", diffuseColor);
    data.shader.setVec3("pointLights[3].specular", lampColor * (0.55f * s));
    data.shader.setFloat("pointLights[3].constant", 1.0f);
    data.shader.setFloat("pointLights[3].linear", 0.09f);
    data.shader.setFloat("pointLights[3].quadratic", 0.032f);
  } else {
    data.shader.setVec3("pointLights[3].position", lightPos);
    data.shader.setVec3("pointLights[3].ambient", 0.0f, 0.0f, 0.0f);
    data.shader.setVec3("pointLights[3].diffuse", 0.0f, 0.0f, 0.0f);
    data.shader.setVec3("pointLights[3].specular", 0.0f, 0.0f, 0.0f);
    data.shader.setFloat("pointLights[3].constant", 1.0f);
    data.shader.setFloat("pointLights[3].linear", 0.0f);
    data.shader.setFloat("pointLights[3].quadratic", 0.0f);
  }

  // 手电（聚光）：压暗一档，锥角适中
  data.shader.setVec3("spotLight.position", data.camera.Position);
  data.shader.setVec3("spotLight.direction", data.camera.Front);
  data.shader.setVec3("spotLight.ambient", 0.0f, 0.0f, 0.0f);
  if (data.spotLightEnabled) {
    const float s = data.spotLightIntensity;
    data.shader.setVec3("spotLight.diffuse", 1.05f * s, 1.05f * s, 1.0f * s);
    data.shader.setVec3("spotLight.specular", 0.7f * s, 0.7f * s, 0.65f * s);
  } else {
    data.shader.setVec3("spotLight.diffuse", 0.0f, 0.0f, 0.0f);
    data.shader.setVec3("spotLight.specular", 0.0f, 0.0f, 0.0f);
  }
  data.shader.setFloat("spotLight.constant", 1.0f);
  data.shader.setFloat("spotLight.linear", 0.09f);
  data.shader.setFloat("spotLight.quadratic", 0.028f);
  data.shader.setFloat("spotLight.cutOff", glm::cos(glm::radians(15.0f)));
  data.shader.setFloat("spotLight.outerCutOff", glm::cos(glm::radians(22.0f)));
}

void drawLightCube(RendererData& data, const glm::mat4& projection, const glm::mat4& view,
                   const glm::vec3& lightPos, const glm::vec3& lampColor) {
  if (!data.lampShader.ID || !data.lightCubeVAO) return;
  data.lampShader.use();
  data.lampShader.setVec3("lampColor", lampColor);
  data.lampShader.setMat4("projection", projection);
  data.lampShader.setMat4("view", view);
  glm::mat4 lightModel(1.0f);
  lightModel = glm::translate(lightModel, lightPos);
  lightModel = glm::scale(lightModel, glm::vec3(0.05f));
  data.lampShader.setMat4("model", lightModel);
  glBindVertexArray(data.lightCubeVAO);
  glDrawArrays(GL_TRIANGLES, 0, 36);
  glBindVertexArray(0);
}

}  // namespace

void Render::frame(RendererData& data, const std::map<int, glm::mat4>* boneMatrices) {
  if (!data.ready) return;

  glClearColor(0.12f, 0.13f, 0.16f, 1.0f);
  glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
  if (!data.model.loaded() || !data.shader.ID) return;

  const float dt = 1.0f / 60.0f;
  data.elapsed += dt;

  // DebutSequence：easeOutCubic 管收尾；进场中忽略手势/惯性
  float debutYaw = 0.0f;
  float drawScale = data.modelScale;
  if (data.debut.active()) {
    data.debut.tick(dt);
    data.distance = data.debut.distance();
    drawScale = data.debut.scale();
    debutYaw = data.debut.yawRadians();
    if (!data.debut.active()) {
      data.debut.settle(data.arcball, data.modelScale);
      drawScale = data.modelScale;
      debutYaw = 0.0f;
    }
  }

  // 模型平移到原点再缩放：大单位 FBX 与点光源/相机同一套世界尺度
  const glm::vec3 center = data.model.center();
  data.camera.SetOrbit(glm::vec3(0.0f), data.distance, data.camYaw, data.camPitch);
  // 左右按钮：沿水平 Right 平移相机与注视点（改相机位置，不是转 yaw）
  glm::vec3 pan(0.0f);
  if (std::fabs(data.camPan) > 1e-5f) {
    glm::vec3 right = data.camera.Right;
    right.y = 0.0f;
    if (glm::dot(right, right) > 1e-8f) {
      right = glm::normalize(right);
      pan += right * data.camPan;
    }
  }
  if (std::fabs(data.camPanY) > 1e-5f) {
    pan += data.camera.Up * data.camPanY;
  }
  if (glm::dot(pan, pan) > 1e-10f) {
    data.camera.Position += pan;
    data.camera.LookAtPoint(pan);
  }

  data.explode.tick(dt);
  const glm::mat4 preModel =
      glm::rotate(glm::mat4(1.0f), debutYaw, glm::vec3(0.0f, 1.0f, 0.0f)) *
      glm::scale(glm::mat4(1.0f), glm::vec3(drawScale)) *
      glm::translate(glm::mat4(1.0f), -center);
  // 「自动转动」开启时，选中零件会把整模转到该零件正对相机；关闭时选中只高亮
  if (!data.debut.active()) {
    const Explode* faceEx = data.explode.prepared() ? &data.explode : nullptr;
    if (data.faceCamera.tick(dt, data.arcball, preModel, data.camera.Position,
                             data.pick.selected(), faceEx)) {
      data.inertia.reset();
    }
  }

  float idx = 0.0f, idy = 0.0f;
  if (!data.debut.active() && !data.faceCamera.animating() && data.inertia.tick(idx, idy)) {
    data.arcball.drag(idx, idy, data.camera.Right, data.camera.Up);
  }

  glm::mat4 model = data.arcball.rotationMatrix() * preModel;

  glm::mat4 view = data.camera.GetViewMatrix();
  const float aspect = static_cast<float>(data.width) / static_cast<float>(data.height);
  const float nearPlane = std::max(0.01f, data.distance * 0.001f);
  const float farPlane = std::max(100.0f, data.distance * 20.0f);
  glm::mat4 projection =
      glm::perspective(glm::radians(data.camera.Zoom), aspect, nearPlane, farPlane);

  const glm::vec3 lampColor = data.pointLightColor;
  const glm::vec3 lightPos(data.lightX, data.lightY, data.lightZ);

  if (data.pointLightEnabled) {
    drawLightCube(data, projection, view, lightPos, lampColor);
  }

  data.shader.use();
  data.shader.setMat4("projection", projection);
  data.shader.setMat4("view", view);
  applyLightingUniforms(data, lightPos, lampColor);

  // 透视很简单：未选中件 alpha 降低，选中件黄色且不透明
  const int selected = data.pick.selected();
  const bool doExplode = data.explode.prepared() && data.explode.amount() > 1e-5f;
  const bool meshOnly = data.partIsolate.meshOnlyActive(selected);
  const bool isolate = data.partIsolate.active(selected);

  auto drawMesh = [&](size_t i) {
    glm::mat4 meshModel = model;
    if (doExplode) {
      meshModel = model * data.explode.offsetMatrix(static_cast<int>(i));
    }
    data.shader.setMat4("model", meshModel);
    const bool visualSelected = !meshOnly && selected == static_cast<int>(i);
    data.shader.setFloat("selectBoost", visualSelected ? 1.0f : 0.0f);
    data.shader.setFloat("selectYellow", !meshOnly && data.partIsolate.yellow(static_cast<int>(i), selected) ? 1.0f : 0.0f);
    data.shader.setFloat("meshAlpha", meshOnly ? 1.0f : data.partIsolate.alpha(static_cast<int>(i), selected));
    data.model.meshes[i].Draw(data.shader, boneMatrices);
  };

  if (meshOnly) {
    drawMesh(static_cast<size_t>(selected));
  } else if (!isolate) {
    for (size_t i = 0; i < data.model.meshes.size(); ++i) drawMesh(i);
  } else {
    const GLboolean wasBlend = glIsEnabled(GL_BLEND);
    glEnable(GL_BLEND);
    glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
    glDepthMask(GL_FALSE);
    for (size_t i = 0; i < data.model.meshes.size(); ++i) {
      if (static_cast<int>(i) != selected) drawMesh(i);
    }
    glDepthMask(GL_TRUE);
    drawMesh(static_cast<size_t>(selected));
    if (!wasBlend) glDisable(GL_BLEND);
  }

  data.lastModel = model;
  data.lastView = view;
  data.lastProj = projection;
}
