(ns editor.go-name
  (:require [clojure.data.json :as json]
            [clojure.string :as string]
            [dynamo.graph :as g]
            [editor.build-target :as bt]
            [editor.collection :as collection]
            [editor.game-object :as game-object]
            [editor.geom :as geom]
            [editor.outline :as outline]
            [editor.resource-node :as resource-node]
            [editor.workspace :as workspace]))

(defn- read-name [_ _ readable]
  (let [value (json/read-str (slurp readable :encoding "UTF-8") :key-fn keyword)
        name (get value :name "")
        display? (get value :display_in_tree true)]
    (when-not (and (map? value) (string? name) (boolean? display?))
      (throw (ex-info "GOName requires a string name and a boolean display_in_tree." {})))
    {:name name :display-in-tree display?}))

(defn- write-name [{:keys [name display-in-tree]}]
  (json/write-str {:name name :display_in_tree display-in-tree} :escape-unicode false))

(defn- build-name [resource _ {:keys [name]}]
  {:resource resource
   :content (clojure.lang.Reflector/invokeStaticMethod
              ^Class (workspace/load-class! "com.dynamo.bob.pipeline.GONameBuilder")
              "compileText" (object-array [name]))})

(g/defnk produce-build-targets [_node-id resource name]
  (if (not= -1 (.indexOf ^String name (int 0)))
    (g/error-fatal "Name cannot contain a NUL character." {:node-id _node-id :label :name})
    [(bt/with-content-hash
       {:node-id _node-id :resource (workspace/make-build-resource resource)
        :build-fn build-name :user-data {:name name}})]))

(g/defnode GONameNode
  (inherits resource-node/ResourceNode)
  (property name g/Str (default "")
    (dynamic read-only? (g/fnk [_node-id] (g/override? (g/now) _node-id)))
    (dynamic tooltip (g/constantly "Object name. Read in game using go.get(component_url, \"text\").")))
  (property display-in-tree g/Bool (default true)
    (dynamic label (g/constantly "Display in tree"))
    (dynamic read-only? (g/fnk [_node-id] (g/override? (g/now) _node-id)))
    (dynamic tooltip (g/constantly "Display this name instead of the game object ID in the Outline.")))
  (display-order [:name :display-in-tree])
  (output save-value g/Any (g/fnk [name display-in-tree] {:name name :display-in-tree display-in-tree}))
  ;; Carry the name along existing outline connections, so edits and Undo/Redo
  ;; invalidate the ordinary graph cache without polling or changing GO IDs.
  (output node-outline outline/OutlineData :cached
          (g/fnk [_node-id name display-in-tree]
            {:node-id _node-id :node-outline-key "GOName" :label "GOName"
             :icon "icons/32/Icons_11-Script-general.png" :children []
             ::tree-name (when (and display-in-tree (not (string/blank? name))) name)}))
  (output scene g/Any (g/fnk [_node-id] {:node-id _node-id :aabb geom/empty-bounding-box :children []}))
  (output build-targets g/Any :cached produce-build-targets))

(defn- load-name [_ {:keys [node-id source-value]}]
  [(g/set-property node-id :name (:name source-value))
   (g/set-property node-id :display-in-tree (:display-in-tree source-value))])

(defn- wrap-prototype-outline [original args]
  (let [result (original args)
        name (some #(get-in % [:alt-outline ::tree-name])
                   (sort-by :node-outline-key (:child-outlines args)))]
    (cond-> (assoc result ::tree-name name)
      name (assoc :label name))))

(defn- wrap-instance-outline [original args]
  (let [result (original args)
        name (::tree-name (:source-outline args))]
    (cond-> result name (assoc :label name))))

(defn- install-wrapper! [target wrapper-var]
  ;; Preserve fnk metadata and install only once, including extension reloads.
  ;; Call the wrapper Var so reloading this file updates behavior in place.
  (alter-var-root target
    (fn [original]
      (if (::wrapped (meta original))
        original
        (with-meta (fn [args] (wrapper-var original args))
          (assoc (meta original) ::wrapped true))))))

(defn- outline-producer [node-type]
  (let [producer (get-in @node-type [:output :node-outline :fn])]
    (when-not (var? producer)
      (throw (ex-info "GOName: this Defold version has an unsupported outline implementation." {})))
    producer))

(fn [workspace]
  (install-wrapper! (outline-producer game-object/GameObjectNode) #'wrap-prototype-outline)
  (doseq [producer (distinct (map outline-producer
                              [collection/GameObjectInstanceNode
                               collection/EmbeddedGOInstanceNode
                               collection/ReferencedGOInstanceNode]))]
    (install-wrapper! producer #'wrap-instance-outline))
  (g/transact
    (workspace/register-resource-type workspace
      :ext "goname" :build-ext "scriptc" :label "GOName" :node-type GONameNode
      :textual? true :language "json" :read-fn read-name :write-fn write-name :load-fn load-name
      :icon "icons/32/Icons_11-Script-general.png" :category "Components"
      :view-types [:scene :text] :tags #{:component :overridable-properties}
      :tag-opts {:component {:transform-properties #{}}}
      :template "/extensions/go_name/editor/resources/templates/template.goname")))
