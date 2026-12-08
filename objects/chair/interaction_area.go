components {
  id: "collisionobject"
  component: "/objects/chair/chair_area.collisionobject"
}
components {
  id: "goregistry"
  component: "/scripts/tools/goregestry/goregistry.script"
}
embedded_components {
  id: "goname"
  type: "goname"
  data: "{\"name\":\"interaction_area\",\"display_in_tree\":true}"
}
embedded_components {
  id: "gotype"
  type: "gotype"
  data: "{\"type\":\"Area\",\"display_in_tree\":true}"
}
