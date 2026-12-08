components {
  id: "chair"
  component: "/objects/chair/chair.model"
}
components {
  id: "goregistry"
  component: "/scripts/tools/goregestry/goregistry.script"
}
embedded_components {
  id: "goname"
  type: "goname"
  data: "{\"name\":\"chair\",\"display_in_tree\":true}"
}
embedded_components {
  id: "gotype"
  type: "gotype"
  data: "{\"type\":\"Chair\",\"display_in_tree\":true}"
}
