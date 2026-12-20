Output docs/assets/demo.gif

Set Shell "bash"
Set FontSize 14
Set Width 1200
Set Height 680
Set Padding 18
Set Theme "Catppuccin Mocha"

Type "# Azure AKS GitOps & Multi-Cloud Platform Blueprint"
Enter
Sleep 600ms

Type "terraform -chdir=infra/terraform test"
Enter
Sleep 4s

Type "kyverno test gitops/platform"
Enter
Sleep 3s

Type "cd services/orders-microservice && go test -race ./... && cd ../.."
Enter
Sleep 3s

Type "kubectl get peerauthentication,rollout,virtualservice -n orders"
Enter
Sleep 2500ms

Type "ansible-lint ansible/ && packer validate packer/ubuntu-cis-runner.pkr.hcl"
Enter
Sleep 4s
