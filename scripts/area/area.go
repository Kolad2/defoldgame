components {
  id: "area"
  component: "/scripts/tools/goregestry/goregistry.script"
}
embedded_components {
  id: "collisionobject"
  type: "collisionobject"
  data: "type: COLLISION_OBJECT_TYPE_STATIC\n"
  "mass: 0.0\n"
  "friction: 0.1\n"
  "restitution: 0.5\n"
  "group: \"default\"\n"
  "mask: \"default\"\n"
  ""
}
embedded_components {
  id: "name"
  type: "stringmeta"
  data: ""
}
