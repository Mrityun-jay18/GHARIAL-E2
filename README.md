<p align="center">
  <img src="assets/gharial_e2_banner.png" alt="GHARIAL-E2 Hero Banner" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Course-AC4602_5G_AI-0B2545?style=for-the-badge" alt="Course">
  <img src="https://img.shields.io/badge/Platform-MATLAB_R2021a+-0076A8?style=for-the-badge" alt="MATLAB">
  <img src="https://img.shields.io/badge/URLLC_Latency-0.00_ms-1B873F?style=for-the-badge" alt="Latency">
  <img src="https://img.shields.io/badge/SLA_Compliance-100.0%25-00BFA5?style=for-the-badge" alt="SLA">
  <img src="https://img.shields.io/badge/E2_Security-Memristor_PUF_%26_TRNG-6A1B9A?style=for-the-badge" alt="Security">
  <img src="https://img.shields.io/badge/License-MIT-blue?style=for-the-badge" alt="License">
</p>

---

# GHARIAL-E2

**Official Title:** *Zero-Trust Safe-DRL: Memristor-Secured O-RAN Near-RT RIC xApp for Dynamic Network Slicing with Latency Guarantees*

**Repository Owner:** Mrityun Jay G (Safe-DRL xApp, Safety Shield & Benchmark)  
**Project Partner:** Amrita Kiran S  
**Faculty Guide:** Dr. K. Anand, M.E., Ph.D. — Associate Professor, Department of EC(ACT)  
**Institution:** Chennai Institute of Technology (CIT), Anna University — Course `AC4602`

> **Why `GHARIAL-E2`?**  
> Named after the critically endangered **Indian Gharial** (*Gavialis gangeticus*), whose slender snout contains ultra-sensitive sensory receptors capable of detecting the faintest underwater disturbance within milliseconds. Likewise, `GHARIAL-E2` monitors the open **O-RAN E2 interface** in real time to detect and quarantine rogue gNodeBs (`HD = 40.6%`) and replay attacks while keeping URLLC latency strictly under `1.0 ms`.

---

## Problem vs. Solution

<p align="center">
  <img src="assets/gharial_e2_problem_vs_solution.png" alt="GHARIAL-E2 Problem vs Solution" width="100%">
</p>

A 20 MHz 5G NR carrier (**100 PRBs**) must simultaneously serve **eMBB** (high-throughput video), **URLLC** (strict `< 1.0 ms` mission-critical traffic), and **mMTC** (massive IoT sensors). Existing systems fail in three ways:
1. **Static Slicing (`50/30/20`)** wastes idle bandwidth and spikes to **`11.67 ms`** under emergency bursts.
2. **Unshielded Pure DRL** learns by trial-and-error and crashes to **`31.56 ms`** during exploration.
3. **Open O-RAN E2 Interfaces** lack hardware-rooted authentication, exposing schedulers to spoofed queues and replay attacks.

---

## System Architecture

<p align="center">
  <img src="assets/gharial_e2_architecture.png" alt="GHARIAL-E2 System Architecture" width="100%">
</p>

### 3-Pillar Closed-Loop Control (`10 ms` Near-RT RIC Interval)
1. **Memristor Hardware Root-of-Trust (`MemristorSecurity.m`):** Direct behavioral implementation of our co-authored research paper (*64-bit PUF*, $\mu_R = 50\,\text{k}\Omega$, $\sigma_R = 10\%$, *log-normal TRNG* `32-bit` single-use nonces). Blocks rogue base stations (`HD > 5%`) and eliminates replay attacks.
2. **Safe-DRL Policy-Gradient xApp (`ORANEnv.m` + `run_step4_5_train_xapp.m`):** Learns dynamic `100-PRB` slicing ratios across `150` episodes (`15,000` simulated `10 ms` slots) using pure core MATLAB (zero paid toolboxes required).
3. **Deterministic Safety Shield (`SafetyShield.m`):** Computes $N_{\min}^{\text{URLLC}} = \lceil Q_{\text{URLLC}} / (C_{\text{PRB}} \cdot \tau_{\text{deadline}}) \rceil$ *after* packets enqueue and *before* transmission—borrowing PRBs from eMBB/mMTC to guarantee **`< 1.0 ms`** latency deterministically.

---

## Verified MATLAB Results

### 3-Way Comparative Benchmark (`200` Slots, Dual Traffic Bursts)

<p align="center">
  <img src="assets/gharial_e2_benchmark_results.png" alt="GHARIAL-E2 Benchmark Results" width="100%">
</p>

| Metric | Static Slicing (`50/30/20`) | Unshielded Pure DRL | **GHARIAL-E2 (Proposed)** |
| :--- | :---: | :---: | :---: |
| **Peak URLLC Latency** | `11.67 ms` | `31.56 ms` | **`0.00 ms`** |
| **URLLC SLA Breaches (`> 1.0 ms`)** | `9` | `7` | **`0`** |
| **SLA Compliance Rate** | `95.5%` | `96.5%` | **`100.0%`** |
| **Avg eMBB Throughput** | `40.17 Mbps` | `40.15 Mbps` | **`39.83 Mbps`** |
| **Zero-Trust E2 Auth Verified** | N/A | N/A | **`200 / 200`** |

### Memristor PUF & TRNG Zero-Trust E2 Security

<p align="center">
  <img src="assets/gharial_e2_memristor_security.png" alt="GHARIAL-E2 Memristor Security Verification" width="100%">
</p>

### Safe-DRL Training Checkpoints (`150` Episodes / `15,000` Slots)

<p align="center">
  <img src="assets/gharial_e2_training_milestones.png" alt="GHARIAL-E2 Training Checkpoints" width="100%">
</p>

- **Step 2 Safety Shield Check (`100` slots):** Without Shield = `11.67 ms` (`4` breaches) vs. **With Shield = `0.00 ms` (`0` breaches, `13` shield interventions)**.
- **Step 5 Training Checkpoints:** Zero (`0`) URLLC SLA breaches across **all `150` training episodes**.

---

## Repository Structure

```text
GHARIAL-E2/
├── assets/
│   ├── gharial_e2_banner.png              # Repository hero banner
│   ├── gharial_e2_logo.png                # Emblem / badge logo
│   ├── gharial_e2_architecture.png        # End-to-end O-RAN architecture
│   ├── gharial_e2_problem_vs_solution.png # Problem vs. Solution poster
│   ├── gharial_e2_benchmark_results.png   # Verified 3-way benchmark chart
│   ├── gharial_e2_memristor_security.png  # 64-bit PUF heatmap & scorecard
│   └── gharial_e2_training_milestones.png # Safe-DRL training checkpoints
├── matlab/
│   ├── SliceTrafficGenerator.m            # Step 1: 5G 100-PRB queue simulator
│   ├── run_step1_simulation.m             # Step 1: Static slicing failure proof
│   ├── SafetyShield.m                     # Step 2: Deterministic <1 ms shield
│   ├── run_step2_simulation.m             # Step 2: Before vs. after verification
│   ├── MemristorSecurity.m                # Step 3: 64-bit PUF & 32-bit TRNG
│   ├── run_step3_simulation.m             # Step 3: Auth, replay & rogue tests
│   ├── ORANEnv.m                          # Step 4: O-RAN MDP RL environment
│   ├── run_step4_5_train_xapp.m           # Step 5: Policy-gradient xApp trainer
│   ├── run_step6_benchmark.m              # Step 6: 3-way benchmark & plot
│   └── run_step7_dashboard.m              # Step 7: Live interactive viva GUI
├── docs/
│   ├── AC4602_Literature_Survey_GHARIAL_E2.xlsx  # 15-paper IEEE survey
│   └── GHARIAL_E2_Mobile_Notes.html              # Quick viva notes page
├── python/
│   ├── traffic_generator.py               # Early Python traffic prototype
│   └── requirements.txt                   # Optional Python dependencies
├── LICENSE
├── .gitignore
└── README.md
```

---

## Quick Start (MATLAB Desktop or MATLAB Online)

No paid toolboxes are required — all scripts run on **base MATLAB** (R2021a+ or MATLAB Online).

```matlab
% 1. Navigate to the matlab directory
cd('matlab')

% 2. Run the full 7-step GHARIAL-E2 pipeline
run_step1_simulation       % Baseline static slicing failure
run_step2_simulation       % Deterministic Safety Shield check
run_step3_simulation       % Memristor PUF & TRNG E2 security check
run_step4_5_train_xapp     % Train Safe-DRL xApp (saves trained_xapp_model.mat)
run_step6_benchmark        % 3-way comparative benchmark (Review 3)
run_step7_dashboard        % Interactive live control dashboard (Model Viva)
```

---

## Citation & Related Work

This repository integrates hardware security primitives from our co-authored research paper:

> Mrityun Jay G, Amrita Kiran S, Dr. Ezhilarasi P, and Dr. Anand K, *"Simulation Framework for Memristor-Based Hardware Security Primitives: PUF and TRNG Analysis,"* Department of Electronics and Communication (Advanced Communication Technology), Chennai Institute of Technology, Chennai, India.

---

## Team

<p align="center">
  <img src="assets/gharial_e2_logo.png" alt="GHARIAL-E2 Logo" width="120">
</p>

- **Mrityun Jay G** — `mrityunjayg.act2024@citchennai.net`
- **Amrita Kiran S** — `amritakirans.act2024@citchennai.net`
- **Faculty Advisor:** Dr. K. Anand, M.E., Ph.D. — `anandk.ece@citchennai.net`

*Push target: `https://github.com/YOUR_MRITYUN_USERNAME/GHARIAL-E2.git`*

## License

Licensed under the [MIT License](LICENSE).
