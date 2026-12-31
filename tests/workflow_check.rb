# Run from the platform root. Optional arguments are service checkout paths.
require 'yaml'

def workflow(path)
  text = File.read(path)
  data = YAML.safe_load(text)
  abort "Unexpected permissions in #{path}" unless data['permissions'] == {'contents' => 'read'}
  data.fetch('jobs').each_value do |job|
    Array(job['steps']).each do |step|
      action = step['uses']
      next unless action
      abort "Unpinned action in #{path}" unless action.match?(/@[0-9a-f]{40}\z/)
      if action.start_with?('actions/checkout@')
        abort "Persisted checkout credentials in #{path}" unless step.dig('with', 'persist-credentials') == false
      end
    end
  end
  data
end

def ordered(job, commands)
  steps = job.fetch('steps')
  position = -1
  commands.each do |cmd|
    index = steps.index { |step| step.fetch('run', '').include?(cmd) }
    abort "Missing or out of order: #{cmd}" unless index && index > position
    abort "Optional check: #{cmd}" if steps[index]['continue-on-error'] || steps[index]['if']
    position = index
  end
end

platform = workflow('.github/workflows/platform.yml')
ordered(platform.fetch('jobs').fetch('verify'), ['scan.sh platform', 'make check'])
puts 'Platform workflow checks passed.'

ARGV.each do |repo|
  ci_path = File.join(repo, '.github/workflows/ci.yaml')
  ci = workflow(ci_path)
  abort "Privileged operation in #{repo} verification" if File.read(ci_path).match?(/secrets\.|docker (login|push)|kubectl/)
  ordered(ci.fetch('jobs').fetch('verify'), ['scan.sh source', 'make check', 'docker build', 'scan.sh image'])

  release = workflow(File.join(repo, '.github/workflows/deploy.yaml'))
  # Ruby YAML 1.1 can parse the key "on" as true.
  events = release['on'] || release[true]
  abort "Unexpected release trigger in #{repo}" unless events.keys == ['workflow_dispatch']
  abort 'Unsafe confirmation default' unless events.dig('workflow_dispatch', 'inputs', 'confirm_deploy', 'default') == false
  verify = release.fetch('jobs').fetch('verify')
  deploy = release.fetch('jobs').fetch('build-and-deploy')
  abort 'Unexpected verification workflow' unless verify['uses'] == './.github/workflows/ci.yaml' && !verify.key?('secrets')
  gate = "github.ref == 'refs/heads/main' && inputs.confirm_deploy && vars.ENABLE_AKS_DEPLOY == 'true'"
  abort "Release controls changed in #{repo}" unless verify['if'] == gate && deploy['needs'] == 'verify' &&
    deploy['if'] == "needs.verify.result == 'success' && #{gate}"
  ordered(deploy, ['docker build', 'scan.sh image "$IMAGE"', 'docker login', 'docker push "$IMAGE"', 'kubectl set image'])
  puts "#{File.basename(repo)} verification and release controls passed."
end
