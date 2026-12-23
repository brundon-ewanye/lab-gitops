# lab-gitops

Lab GitOps complet sur un cluster k3s : déploiement continu avec ArgoCD, infrastructure décrite avec Terraform, chaîne CI avec contrôles de sécurité, supervision et journaux centralisés.

## Architecture

- **k3s** : cluster Kubernetes léger sur une VM Debian (API sur le port 6443, Traefik en ingress sur les ports 80 et 443).
- **Terraform** : installe ArgoCD, Prometheus, Grafana, Loki et Alloy avec des versions de charts figées (`terraform/`).
- **ArgoCD** : synchronise l'application `demo` depuis ce dépôt, avec synchronisation automatique, suppression des ressources retirées (`prune`) et correction des écarts manuels (`selfHeal`).
- **Chart Helm `charts/demo`** : application nginx durcie (utilisateur non root, système de fichiers en lecture seule, capacités retirées, profil seccomp).
- **Image** : `ghcr.io/brundon-ewanye/lab-demo`, construite par la CI à partir de `app/Dockerfile`.

## Chaîne CI

GitHub Actions (`.github/workflows/ci.yml`) :
- `terraform fmt -check`, `terraform validate`, `helm lint`
- détection de secrets avec gitleaks
- analyse des configurations avec Trivy (HIGH et CRITICAL)
- construction de l'image, analyse Trivy (CRITICAL), publication sur ghcr.io

Le fichier `.gitlab-ci.yml` reprend les contrôles de validation pour GitLab CI (`terraform-validate`, `helm-lint`, `trivy-config`, détection de secrets). Les trois premiers jobs ont été exécutés en local avec `gitlab-ci-local`, car l'exécution sur gitlab.com demande une vérification de compte.

Les 4 vulnérabilités nginx sans correctif amont sont acceptées dans `.trivyignore`, avec justification et date d'expiration (31/01/2027).

## Supervision et journaux

- **Prometheus** : règle d'enregistrement `sli:demo_availability:ratio` (disponibilité des réplicas) et alerte `DemoIndisponible` (SLI < 1 pendant 2 minutes, étiquette `owner=brundon`).
- **Alertmanager** : reçoit les alertes (port 9093).
- **Grafana** : sources de données Prometheus et Loki (port 3000).
- **Loki et Alloy** : Alloy lit les journaux des pods et les envoie à Loki (port 3100), avec les étiquettes `namespace`, `pod`, `container`, `app` et `owner`.

Test de panne réalisé : le nœud est mis en `cordon`, un pod `demo` est supprimé, le SLI tombe à 0,667 et l'alerte passe en `PENDING` avec le bon propriétaire, puis le nœud est remis en service.

## Captures

Dans `docs/` : ArgoCD synchronisé, CI verte, règles Prometheus, SLI normal et en chute, alerte en attente, alerte reçue par Alertmanager, journaux dans Grafana, pipeline GitLab CI exécuté en local.

## Démarrage

```bash
cd terraform
terraform init
terraform apply
kubectl apply -f argocd/demo-app.yaml
curl -H "Host: demo.lab.local" http://localhost
```

## Sécurité

Aucun secret n'est stocké dans le dépôt. L'état Terraform (`*.tfstate`) et le dossier `.terraform/` sont exclus par `.gitignore`.
