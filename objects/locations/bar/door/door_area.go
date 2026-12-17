components {
  id: "goregistry"
  component: "/scripts/tools/goregestry/goregistry.script"
}
embedded_components {
  id: "collisionobject"
  type: "collisionobject"
  data: "type: COLLISION_OBJECT_TYPE_STATIC\n"
  "mass: 0.0\n"
  "friction: 0.1\n"
  "restitution: 0.5\n"
  "group: \"interaction\"\n"
  "mask: \"interaction\"\n"
  "embedded_collision_shape {\n"
  "  shapes {\n"
  "    shape_type: TYPE_MESH\n"
  "    position {\n"
  "    }\n"
  "    rotation {\n"
  "    }\n"
  "    index: 0\n"
  "    count: 0\n"
  "    id: \"doorway_shape\"\n"
  "    mesh_scene: \"/assets/models/door/area.glb\"\n"
  "    mesh_name: \"area\"\n"
  "    mesh_index: 0\n"
  "  }\n"
  "}\n"
  ""
}
embedded_components {
  id: "goname"
  type: "goname"
  data: "{\"name\":\"doorway_area\",\"display_in_tree\":true}"
}
embedded_components {
  id: "gotype"
  type: "gotype"
  data: "{\"type\":\"Area\",\"display_in_tree\":true}"
}
