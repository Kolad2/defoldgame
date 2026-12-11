components {
  id: "model"
  component: "/objects/locations/outdoor/ground.model"
}
components {
  id: "goregistry"
  component: "/scripts/tools/goregestry/goregistry.script"
}
embedded_components {
  id: "goname"
  type: "goname"
  data: "{\"name\":\"ground\",\"display_in_tree\":true}"
}
embedded_components {
  id: "gotype"
  type: "gotype"
  data: "{\"type\":\"Ground\",\"display_in_tree\":true}"
}
