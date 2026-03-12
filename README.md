# Kubernetes Homelab: KVM/libvirt + OpenTofu + Ansible (lab.local)

Este repositorio contiene el código y playbooks para levantar un laboratorio Kubernetes reproducible:

- 1 control-plane (`cp1`)
- 2 workers (`w1`, `w2`)
- 1 VM de servicios (`svc1`) con DNS (Bind9) + NFS

## Topología

IPs sugeridas:

- svc1: 192.168.100.210
- cp1 : 192.168.100.211
- w1  : 192.168.100.212
- w2  : 192.168.100.213

Dominio: `lab.local`

## Estructura

- `infra/` → OpenTofu (libvirt provider) para VMs + discos + cloud-init
- `cloud-init/` → templates cloud-init (netplan estático)
- `ansible/` → playbooks (DNS/NFS + kubeadm)
- `docs/` → capturas e instrucciones

## Requisitos

En el host:

- KVM/libvirt funcionando
- OpenTofu instalado
- Ansible instalado
- Bridge `br0` activo (conectado a la LAN)

## Pasos (Quickstart)

### 1) Infra (OpenTofu)

```bash
cd infra
tofu init

# usar terraform.tfvars.example como referencia y crear tu terraform.tfvars local
tofu apply -auto-approve
2) Configuración (Ansible)
cd ansible

# usar inventory.ini.example como referencia y crear tu inventory.ini local
ansible -i inventory.ini all -m ping

# DNS + NFS en svc1
ansible-playbook -i inventory.ini 01_svc_dns_nfs.yml

# Kubernetes (kubeadm init + join + flannel)
ansible-playbook -i inventory.ini 02_k8s_kubeadm.yml
3) Administrar desde el host (kubectl + KUBECONFIG)

Copiar kubeconfig desde cp1:

mkdir -p ~/.kube
scp dev@192.168.100.211:/home/dev/.kube/config ~/.kube/rbaclab-config
chmod 600 ~/.kube/rbaclab-config

export KUBECONFIG=~/.kube/rbaclab-config
kubectl get nodes -o wide
Capturas

