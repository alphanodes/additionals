# API Extensions

Plugins add fields to the REST API answers of Redmine and of other plugins through `additionals`, for a single record and for lists alike (`GET /issues.json`). Redmine offers no hook in its `*.api.rsb` templates, and the usual workarounds break: a copied template falls behind every Redmine update (and loses its security checks with it), two plugins copying the same template exclude each other, and an overridden helper such as `render_api_custom_values` only works where the template happens to call it.

An API extension is a class that names the template and the element it extends. Redmine's template runs unchanged; `additionals` hands its builder to a proxy, which passes every call on and lets the extensions add their fields before an element closes. This works in JSON and in XML, for templates of Redmine and of any plugin, also if another plugin overrides the template and keeps its structure.

```mermaid
flowchart LR
    T["issues/index.api.rsb<br/>(unchanged)"] --> P[ApiExtensions::Proxy]
    P --> B["Builder<br/>(JSON or XML)"]
    E1[Extension of plugin A] --> P
    E2[Extension of plugin B] --> P
```

API extensions are the only way to extend API answers: templates of plugins do not offer `call_hook` for it.

## Writing an Extension

An extension is a subclass of `ApiExtensions::Base` in `lib/api_extensions/` of the plugin, one class per file. The file name carries a prefix of the plugin, as two files of the same name in two plugins stop the boot. A plugin other than `additionals` declares the directory in its `init.rb`:

```ruby
loader = RedminePluginKit::Loader.new plugin_id: 'my_plugin'
loader.extends %w[api_extensions]
```

```ruby
# lib/api_extensions/my_plugin_group.rb
module ApiExtensions
  class MyPluginGroup < Base
    node 'groups/show',  'group',        record:  :@group
    node 'groups/index', 'groups/group', records: :@groups

    def visible?(group)
      User.current.admin? && !group.builtin?
    end

    def add(api, group)
      api.my_value group.my_value
    end
  end
end
```

`GET /groups.json` then answers `{"groups": [{"id": 10, "name": "A Team", "my_value": "..."}, ...]}`, and the XML answer carries `<my_value>` in each `<group>`. Nothing else is registered: `additionals` loads the classes of all plugins at boot and after every code reload.

## Nodes

`node(template, path, ...)` names where the extension writes:

- **template** is the name of the template as Rails knows it, `issues/index` for `app/views/issues/index.api.rsb`.
- **path** is the path of element names from the root of the answer: `issues/issue` for each issue of the list, `issue` for the single issue, `issue/journals/journal` for a journal of it.
- **`record: :@issue`** takes the record from an instance variable of the view.
- **`records: :@issues`** takes the list from an instance variable; the record of an element is the one with the `id` the template wrote for it, as first value (`api.id issue.id`) or as attribute of the element (`api.journal id: journal.id do`). Elements without a record in the list are left alone.
- **`include: 'name'`** applies the extension only with `?include=name`, as Redmine does with `attachments` or `relations`. Use it for data that makes an answer much larger.
- **`replace: %i[author]`** names keys of the element that the template writes and the extension writes instead (see below).

An extension may declare several nodes. Instance variables and helpers of the template are available through `view`, local variables of the template are not. Only elements with children (written with a block) can be extended; an element written in one call (`api.project id: 1, name: 'Foo'`) cannot.

## Methods

| Method | Called | Purpose |
| --- | --- | --- |
| `preload(records)` | once per answer, before the first record, with the records `visible?` accepts | load what `add` needs for all records at once |
| `visible?(record)` | per record | permissions; `false` skips the record |
| `add(api, record)` | per record, before its element closes | write the fields |
| `replace(api, key, record)` | when the template writes a key named by `replace:` | write the key instead |

One instance serves one answer, so `preload` may keep what it loaded in instance variables. `template` names the answer, for fields that only a single record gets:

```ruby
def add(api, issue)
  api.cost issue.cost
  api.cost_history issue.cost_history if template == 'issues/show'
end
```

Use a class of its own only if the fields for a list and for a single record have little in common. Extensions are not subclassed, a subclass does not get the nodes of its parent; extensions with code in common share it in a module.

### Rules

- **Check permissions per record.** A list holds records of several projects: check against `issue.project`, never against `@project`.
- **Keep the number of queries independent of the list.** Everything `add` reads goes through `preload` (`ActiveRecord::Associations::Preloader`, one grouped query). Test it with `count_sql_queries`: a list of two and a list of seven records cost the same number of queries.
- **A key the template wrote already is not written again** by `add`, so an extension does not duplicate a field another plugin or a template override writes.
- **`replace` only runs when the template writes the key.** If Redmine's template leaves a field out (for example the API key of a user signed in through OAuth), there is nothing to replace: an extension cannot bypass a check of the template.
- **Errors are not rescued.** An exception in an extension fails the answer like an error in the template, so a field never goes missing unnoticed.

## Templates of Your Plugin

API templates of plugins are extended the same way and need nothing for it, as long as they follow what Redmine's templates do:

- write `api.id` first in each element of a list, so `records:` finds the record
- keep a list in an instance variable (`@entries`), not only in a local variable
- ask for the class of the builder through `ApiExtensions.builder(api)`: with extensions `api` is the proxy, and `Redmine::Views::Builders::Xml === api` is false

## Outside of a Request

Code that builds an API answer without a template (a webhook payload, for example) gets the same fields by handing its builder to the extensions with the name of the template it stands in for. The object that calls `wrap` acts as the view: its instance variables are the records, and it must respond to `include_in_api_response?` (include `ApplicationHelper` or a helper that does).

```ruby
def payload(api)
  api = ApiExtensions.wrap api, self, 'issues/show' # @issue is the record
  api.issue do
    api.id @issue.id
    # ...
  end
end
```

## Testing

API tests (`Redmine::ApiTest::Base`) get the answer in both formats with `api_get_json_and_xml` from the `additionals` test helpers:

```ruby
json, xml = api_get_json_and_xml '/groups', headers: credentials('admin')

assert_equal 'value', json['groups'].first['my_value']
assert_equal ['value'], xml.xpath('/groups/group[id=10]/my_value').map(&:text)
```

A test that needs an extension of its own uses an anonymous class, which applies within the block only:

```ruby
extension = Class.new ApiExtensions::Base do
  node 'groups/show', 'group', record: :@group
  define_method(:add) { |api, group| api.marker group.id }
end

ApiExtensions.with_extensions extension do
  get '/groups/10.json', headers: credentials('admin')
end
```
