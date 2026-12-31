# Compare rendered resources with the archived release without a Kubernetes client.
require 'yaml'
require 'open3'

APPS = %w[order-service makeline-service product-service store-front store-admin].freeze
WORKERS = %w[order-service makeline-service].freeze
AZURE = %w[-f helm/azure-release.yaml].freeze

def check(condition, message)
  abort "FAIL: #{message}" unless condition
end

def documents(text)
  text.split(/^---\s*$/).map { |doc| YAML.safe_load(doc) }.compact
end

def render(*args, namespace: 'retailops', reject: nil)
  out, err, status = Open3.capture3('helm', 'template', 'retailops', 'helm/retailops',
                                    '--namespace', namespace, *args)
  if reject
    check(!status.success? && err.include?(reject), "expected #{reject}, got #{err}")
    return
  end
  check(status.success?, err)
  resources = {}
  documents(out).each do |doc|
    key = [doc.fetch('kind'), doc.fetch('metadata').fetch('name')]
    check(!resources.key?(key), "duplicate #{key}")
    check(doc['metadata']['namespace'] == namespace, "namespace for #{key}")
    resources[key] = doc
  end
  resources
end

local = render(namespace: 'demo')
azure = render(*AZURE)
check(local.size == 11 && azure.size == 13, 'unexpected resource count')
check(azure.fetch(['ConfigMap', 'retailops-config']) == YAML.safe_load(File.read('Deployment Files/configmap.yaml')), 'Azure settings')
documents(File.read('Deployment Files/service-account.yaml')).each do |account|
  name = account['metadata']['name']
  check(azure.fetch(['ServiceAccount', name])['metadata'] == account['metadata'], "identity for #{name}")
end

[local, azure].each do |resources|
  cloud = resources.equal?(azure)
  APPS.each do |name|
    original, service = documents(File.read("Deployment Files/#{name}.yaml"))
    expected = original.dig('spec', 'template', 'spec', 'containers', 0)
    dep = resources.fetch(['Deployment', name]).fetch('spec')
    svc = resources.fetch(['Service', name]).fetch('spec')
    labels = dep.dig('template', 'metadata', 'labels')
    pod = dep.dig('template', 'spec')
    container = pod.fetch('containers').first
    identity = cloud && WORKERS.include?(name)
    check(svc['selector'] == dep.dig('selector', 'matchLabels') && labels['app'] == name &&
          svc['selector'] == {'app' => name}, "#{name} selectors")
    check(svc['type'] == (cloud ? service['spec']['type'] : 'ClusterIP'), "#{name} exposure")
    %w[port targetPort].each do |field|
      check(svc['ports'][0][field] == service['spec']['ports'][0][field], "#{name} #{field}")
    end
    check(container['ports'][0]['containerPort'] == svc['ports'][0]['targetPort'], "#{name} target")
    %w[image resources].each { |key| check(container[key] == expected[key], "#{name} #{key}") }
    check(pod['automountServiceAccountToken'] == false && pod.dig('securityContext', 'runAsNonRoot') &&
          pod.dig('securityContext', 'seccompProfile', 'type') == 'RuntimeDefault', "#{name} pod security")
    security = container.fetch('securityContext')
    check(security['allowPrivilegeEscalation'] == false && security['readOnlyRootFilesystem'] &&
          security.dig('capabilities', 'drop') == ['ALL'], "#{name} container security")
    check(pod['serviceAccountName'] == (identity ? name : nil) &&
          labels['azure.workload.identity/use'] == (identity ? 'true' : nil), "#{name} identity")
    refs = Array(container['env']).map { |env| env.dig('valueFrom', 'secretKeyRef', 'key') }.compact
    check(refs == (!cloud && WORKERS.include?(name) ? %w[ORDER_QUEUE_USERNAME ORDER_QUEUE_PASSWORD] : []), "#{name} credentials")
    %w[startupProbe readinessProbe livenessProbe].each do |probe|
      check(container.dig(probe, 'httpGet') == {'path' => '/health', 'port' => 'http'} &&
            container['ports'][0]['name'] == 'http', "#{name} #{probe}")
    end
    if name == 'product-service'
      check(dep['replicas'] == 1 && dep['strategy'] == {'type' => 'Recreate'} &&
            pod['volumes'].any? { |v| v.dig('persistentVolumeClaim', 'claimName') == 'retailops-catalogue' }, 'single catalogue writer')
    else
      check(dep.dig('strategy', 'rollingUpdate') == {'maxUnavailable' => 0, 'maxSurge' => 1}, "#{name} rollout")
    end
  end
end
puts 'Local and Azure profiles match expected routing, images, resources, security and probes.'

candidate = render('--is-upgrade', '--set-string', "apps.store-front.image=demo/front:#{'a' * 40}", namespace: 'demo')
changed = local.keys.select { |key| local[key] != candidate[key] }
check(changed == [['Deployment', 'store-front']], 'isolated image update')
check(render('--is-upgrade', namespace: 'demo') == local, 'baseline render')
puts 'Only Store Front changed during simulated upgrade. Baseline renders consistently.'

render(*AZURE, namespace: 'demo', reject: 'retailops namespace')
render('--set', 'apps.order-service.image=example:latest', reject: 'commit tag')
render('--set', 'catalogueClaim=', reject: 'existing PVC')
render('--set', 'profile=typo', reject: 'profile must be')
puts 'Rejected wrong Azure namespace, floating image tag, missing claim and invalid profile.'
