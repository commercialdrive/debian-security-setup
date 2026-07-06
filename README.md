# Debian 12 Security Setup
**Open-source rootkit, malware, and virus detection with Grafana dashboard for home users.**

This repository provides a **comprehensive, automated security setup** for Debian 12 (or later) to protect against rootkits, malware, viruses, and modern digital threats. It includes:
- **Rootkit detection** (AIDE, RKHunter, chkrootkit)
- **Malware/virus scanning** (ClamAV, Linux Malware Detect)
- **Real-time monitoring** (Falco, Auditd, Zeek)
- **Network protection** (Fail2Ban, UFW)
- **Centralized dashboard** (Grafana + Prometheus) for monitoring and reporting

---

## **Features**
   **Category**          | **Tools**                          | **Purpose**                                  |
 |-----------------------|------------------------------------|---------------------------------------------|
 | **File Integrity**    | AIDE                               | Detect unauthorized file changes            |
 | **Rootkit Detection** | RKHunter, chkrootkit               | Signature-based rootkit detection           |
 | **Antivirus**         | ClamAV                             | Virus/malware scanning                      |
 | **Malware Detection** | Linux Malware Detect (LMD)        | Linux-specific malware detection            |
 | **Runtime Monitoring**| Falco                              | Behavioral analysis (eBPF)                  |
 | **Audit Logging**     | Auditd                             | Log suspicious system activity              |
 | **Brute Force Protection** | Fail2Ban                     | Block brute-force attacks                   |
 | **Network Monitoring**| Zeek                               | Monitor network traffic for threats         |
 | **Dashboard**         | Grafana + Prometheus + Node Exporter | Real-time monitoring and reporting       |

---

## **Installation**
### **Prerequisites**
- Debian 12 (or later)
- `sudo` access
- Internet connection

### **1. Clone the Repository**
```bash
git clone https://github.com/your-username/debian-security-setup.git
cd debian-security-setup
