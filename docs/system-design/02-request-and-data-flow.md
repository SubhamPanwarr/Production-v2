# Production-v2 — Request and data flow

- Date: 2027-01-02
- Status: Draft for review
- Baseline: feature/india-regions-cloudwatch @ b7f9ca1fd2f6070f43a53b0176cca6cedd48367c

## Configured architecture (not live-verified)

The VPC defines two public and two private subnets in two AZs. EKS uses the two private subnets; ingress requests an internet-facing ALB with restricted source CIDR and IP targets. The controller reconciles the Ingress into AWS resources if installed and successfully deployed.

```mermaid
flowchart TD
  Client["Authorized client"] -->|"DNS lookup for ALB hostname"| Resolver["DNS resolver"]
  Resolver -->|"Address returned"| Client
  subgraph Mumbai["Mumbai VPC — configured"]
    ALB["Internet-facing ALB — HTTP 80"]
    Pod["NGINX pod IP — HTTP 80"]
    Static["Static HTML in image"]
    RDS["Private Single-AZ RDS MySQL"]
    NAT["Single NAT Gateway"]
    Egress["Private workload outbound connection"]
    S3["S3 gateway endpoint"]
    ALB -->|"IP target"| Pod
    Pod --> Static
    Egress --> NAT
  end
  Client -->|"HTTP 80 from allowed /32"| ALB
  NAT --> Internet["External service"]
  Egress -->|"S3 route when applicable"| S3
```

RDS is intentionally not connected to NGINX in the diagram. Mounting a database secret does not establish that the application reads or writes the database.

## Guided request lifecycle

1. The client resolves the ALB-provided DNS hostname via a resolver (a custom Route 53 hosted zone is not established by the inspected configuration).
2. The authorized source connects to the internet-facing ALB over HTTP port 80. The ingress uses a templated administrator IPv4 /32; no HTTPS listener or WAF association is defined here.
3. ALB matches the path-prefix rule for / and forwards to a healthy registered pod IP on port 80. The ClusterIP Service defines the desired backend; it is not an extra packet-forwarding hop in IP target mode.
4. NGINX reads a static file from /usr/share/nginx/html, returns index.html for the homepage, or returns 404 if no matching file exists.
5. Response returns through the ALB to the client. No MySQL query is part of this static request.

NAT Gateway is not part of normal inbound ALB-to-pod traffic. It is primarily the outbound internet path for private subnets; S3 traffic can use the configured gateway endpoint where applicable.

## Observability data flow

The exporter sidecar reads the pod-local NGINX stub_status endpoint on 127.0.0.1:8080 and exposes metrics on 9113. The Service declares the metrics port for scraping. The optional ingress NetworkPolicy manifest permits port 80 from the VPC and 9113 from monitoring; the reviewed workloads root does not apply that directory, so enforcement is not established. Monitoring consumers and runtime targets require validation.

## Proposed e-commerce flow (not implemented in the scoped workload)

```mermaid
flowchart LR
  Browser -->|"DNS lookup"| DNS["Route 53 via resolver"]
  DNS -->|"Address"| Browser
  Browser -->|"HTTPS"| ALB["ALB with WAF association"]
  ALB -->|"IP target"| API["Proposed product API"]
  API -->|"Query if needed"| DB["RDS MySQL"]
  DB -->|"Result"| API
  API -->|"Response"| ALB
  ALB -->|"Response"| Browser
```

A future GET /products/101 request would require real application code connecting to MySQL, TLS, domain configuration, WAF policy and explicit security validation. These are proposals, not claims about deployed resources.

## Read-only validation (only when a lab is deployed and the owner authorizes checks)

- Verify identity and expected Kubernetes context privately; do not publish identifiers or secrets.
- Inspect deployment, pod placement, service, ingress and HPA with kubectl get in the production namespace.
- Inspect ALB listeners and healthy target registrations using AWS read-only describe commands.
- From an already authorized client, send one request to the lab homepage; record status, response and timing with secrets and identifying values redacted.
- If checking a future API, verify the database path without logging credentials or customer data.
- Do not create resources merely to validate the diagram.

## Evidence

- [Network](../../terraform/environments/prod/infra/network.tf), [EKS](../../terraform/environments/prod/infra/eks.tf), [database configuration](../../terraform/environments/prod/infra/data-services.tf)
- [ALB controller](../../terraform/environments/prod/addons/alb-controller.tf), [Ingress](../../kubernetes/prod/03-application/ingress.yaml), [Service](../../kubernetes/prod/03-application/service.yaml), [Deployment](../../kubernetes/prod/03-application/deployment.yaml)
- [NGINX configuration](../../app/nginx.conf), [image build](../../app/Dockerfile)
- [NetworkPolicy definition](../../kubernetes/prod/06-network-policy/network-policy.yaml), [workloads root](../../terraform/environments/prod/workloads/main.tf)
