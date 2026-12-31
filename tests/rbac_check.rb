# Check the archived authorization rules without contacting a cluster.
require 'yaml'

resources = {}
File.read('Deployment Files/github-actions-rbac.yaml').split(/^---\s*$/).each do |text|
  next if text.strip.empty?
  doc = YAML.safe_load(text)
  key = [doc.fetch('kind'), doc.fetch('metadata').fetch('name')]
  abort "Unexpected namespace or duplicate #{key}" if doc['metadata']['namespace'] != 'retailops' || resources.key?(key)
  resources[key] = doc
end

%w[order-service makeline-service product-service store-front store-admin].each do |service|
  account = "github-#{service}"
  role = "deploy-#{service}"
  sa = resources.fetch(['ServiceAccount', account])
  abort "Token automount enabled for #{account}" unless sa['automountServiceAccountToken'] == false

  rules = resources.fetch(['Role', role]).fetch('rules')
  expected = {
    'apiGroups' => ['apps'], 'resources' => ['deployments'],
    'resourceNames' => [service], 'verbs' => %w[get patch list watch]
  }
  abort "Unexpected permissions for #{role}" unless rules == [expected]

  binding = resources.fetch(['RoleBinding', role])
  subject = {'kind' => 'ServiceAccount', 'name' => account, 'namespace' => 'retailops'}
  ref = {'apiGroup' => 'rbac.authorization.k8s.io', 'kind' => 'Role', 'name' => role}
  abort "Unexpected binding for #{role}" unless binding['subjects'] == [subject] && binding['roleRef'] == ref
end

abort 'Unexpected extra authorization resources' unless resources.length == 15
puts 'Five deployment accounts each reference one named Deployment through a namespaced Role.'
