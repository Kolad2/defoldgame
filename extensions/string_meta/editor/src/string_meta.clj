(ns editor.string-meta
  (:require [dynamo.graph :as g]
            [editor.build-target :as bt]
            [editor.geom :as geom]
            [editor.resource-node :as resource-node]
            [editor.workspace :as workspace]))

;; The resource is plain UTF-8 text, never Lua code or an expression.
(defn- read-text [_ _ readable] {:text (slurp readable :encoding "UTF-8")})
(defn- write-text [value] (:text value))

(defn- build-text [resource _ {:keys [text]}]
  {:resource resource
   :content (clojure.lang.Reflector/invokeStaticMethod
              ^Class (workspace/load-class! "com.dynamo.bob.pipeline.StringMetaBuilder")
              "compileText" (object-array [text]))})

(g/defnk produce-build-targets [_node-id resource text]
  (if (not= -1 (.indexOf ^String text (int 0)))
    (g/error-fatal "Text cannot contain a NUL character." {:node-id _node-id :label :text})
    [(bt/with-content-hash
       {:node-id _node-id :resource (workspace/make-build-resource resource)
        :build-fn build-text :user-data {:text text}})]))

(g/defnode StringMetaNode
  (inherits resource-node/ResourceNode)
  (property text g/Str (default "")
    (dynamic edit-type (g/constantly {:type :multi-line-text}))
    (dynamic read-only? (g/fnk [_node-id] (g/override? (g/now) _node-id)))
    (dynamic tooltip (g/constantly "UTF-8 text available in game through go.get(component_url, \"text\").")))
  (display-order [:text])
  (output save-value g/Any (g/fnk [text] {:text text}))
  (output scene g/Any (g/fnk [_node-id] {:node-id _node-id :aabb geom/empty-bounding-box :children []}))
  (output build-targets g/Any :cached produce-build-targets))

(defn- load-text [_ {:keys [node-id source-value]}]
  [(g/set-property node-id :text (or (:text source-value) ""))])

(fn [workspace]
  (g/transact
    (workspace/register-resource-type workspace
      :ext "stringmeta" :build-ext "scriptc" :label "StringMeta" :node-type StringMetaNode
      :textual? true :language "text" :read-fn read-text :write-fn write-text :load-fn load-text
      :icon "icons/32/Icons_11-Script-general.png" :category "Components"
      :view-types [:scene :text] :tags #{:component :overridable-properties}
      :tag-opts {:component {:transform-properties #{}}}
      :template "/extensions/string_meta/editor/resources/templates/template.stringmeta")))
