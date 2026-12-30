"""
5G Slice Traffic Generator & Channel Simulator
Course: AC4602 AI-Enabled 5G Communication Systems
Chennai Institute of Technology (CIT) - Anna University
"""

import numpy as np
import matplotlib.pyplot as plt

class SliceTrafficGenerator:
    """
    Simulates multi-slice packet arrivals and queue dynamics for 5G NR.
    - Slices:
        1. eMBB  (Enhanced Mobile Broadband): High volume, video streaming
        2. URLLC (Ultra-Reliable Low-Latency Comm): Autonomous V2X/Medical, <1ms deadline
        3. mMTC  (Massive Machine Type Comm): Smart city IoT sensors, periodic pings
    """
    def __init__(self, total_prbs=100, time_step_ms=10.0, seed=42):
        self.total_prbs = total_prbs          # Standard 20 MHz 5G NR bandwidth (100 PRBs)
        self.time_step_ms = time_step_ms      # O-RAN Near-RT RIC scheduling period (10ms)
        self.rng = np.random.default_rng(seed)

        # PRB transmission capacity (Kilobits per PRB per 10ms slot)
        # Based on average 5G NR 64-QAM / 256-QAM spectral efficiency (3GPP TS 38.214)
        self.bits_per_prb = 80.0  # ~80 kbits per PRB per 10ms slot (8 Mbps per PRB)

        # Queues in Kilobits
        self.queues = {
            "eMBB": 0.0,
            "URLLC": 0.0,
            "mMTC": 0.0
        }

        # Packet Latency deadlines (in milliseconds)
        self.deadlines = {
            "eMBB": 50.0,    # 50 ms tolerant
            "URLLC": 1.0,    # 1.0 ms strict URLLC constraint!
            "mMTC": 500.0    # 500 ms delay tolerant
        }

    def generate_incoming_traffic(self, burst_urllc=False):
        """
        Generates realistic 3GPP traffic patterns for each slice in a 10ms window.
        Returns generated traffic in Kilobits.
        """
        # 1. eMBB: Poisson process with large packet sizes (Video / Web downloads)
        embb_mean_mbps = 40.0  # 40 Mbps average load
        embb_kbits = self.rng.poisson(lam=(embb_mean_mbps * 1000 * (self.time_step_ms / 1000.0)))

        # 2. URLLC: Rare Poisson background + Sudden Heavy Pareto Burst during emergency
        if burst_urllc or (self.rng.random() < 0.08):  # 8% chance of unexpected emergency burst
            urllc_kbits = self.rng.pareto(a=1.5) * 800.0 + 300.0  # Sudden spike
        else:
            urllc_kbits = self.rng.poisson(lam=40.0)  # Low background heartbeat telemetry

        # 3. mMTC: Distributed periodic sensor telemetry
        mmtc_devices = self.rng.poisson(lam=120)       # 120 devices reporting
        mmtc_kbits = mmtc_devices * 1.5               # 1.5 kbits per sensor ping

        return {
            "eMBB": float(embb_kbits),
            "URLLC": float(urllc_kbits),
            "mMTC": float(mmtc_kbits)
        }

    def step(self, prb_allocation, burst_urllc=False):
        """
        Simulate one 10ms scheduling cycle given a PRB allocation dictionary:
        prb_allocation = {"eMBB": prb_1, "URLLC": prb_2, "mMTC": prb_3}
        Total PRBs must equal self.total_prbs (100).
        """
        # 1. Generate new incoming packets
        arrivals = self.generate_incoming_traffic(burst_urllc=burst_urllc)

        for slice_name in self.queues:
            self.queues[slice_name] += arrivals[slice_name]

        # 2. Transmit data using allocated PRBs
        service_capacity = {}
        transmitted = {}
        dropped_bits = {"eMBB": 0.0, "URLLC": 0.0, "mMTC": 0.0}

        for slice_name, prbs in prb_allocation.items():
            cap = prbs * self.bits_per_prb
            service_capacity[slice_name] = cap
            actual_tx = min(self.queues[slice_name], cap)
            transmitted[slice_name] = actual_tx
            self.queues[slice_name] -= actual_tx

        # 3. Calculate latency & SLA violations
        # Latency approximation = Queue length / Service rate
        latencies = {}
        sla_violations = {}
        for slice_name in self.queues:
            service_rate_per_ms = (service_capacity[slice_name] / self.time_step_ms) + 1e-6
            est_latency = self.queues[slice_name] / service_rate_per_ms
            latencies[slice_name] = est_latency
            sla_violations[slice_name] = est_latency > self.deadlines[slice_name]

        return {
            "arrivals": arrivals,
            "allocated_prbs": prb_allocation,
            "transmitted": transmitted,
            "remaining_queues": self.queues.copy(),
            "latencies_ms": latencies,
            "sla_violations": sla_violations
        }

def run_test_simulation(steps=100):
    """
    Demonstrates why traditional STATIC SLICING fails during bursts.
    Allocation: eMBB=50 PRBs, URLLC=30 PRBs, mMTC=20 PRBs.
    """
    sim = SliceTrafficGenerator(total_prbs=100)
    static_allocation = {"eMBB": 50, "URLLC": 30, "mMTC": 20}

    urllc_latencies = []
    urllc_queues = []
    sla_breaches = 0

    print("=" * 65)
    print("RUNNING 5G NETWORK SIMULATOR UNDER STATIC SLICING (50/30/20)")
    print("=" * 65)

    for t in range(steps):
        # Inject an emergency burst at step 40 to 45
        burst = True if 40 <= t <= 45 else False
        result = sim.step(static_allocation, burst_urllc=burst)

        lat = result["latencies_ms"]["URLLC"]
        q = result["remaining_queues"]["URLLC"]
        urllc_latencies.append(lat)
        urllc_queues.append(q)

        if result["sla_violations"]["URLLC"]:
            sla_breaches += 1

    print(f"Total Simulation Slots: {steps} (each 10ms = {steps*10/1000:.1f} seconds)")
    print(f"URLLC SLA Violations (> 1.0 ms): {sla_breaches} / {steps} slots ({sla_breaches/steps*100:.1f}%)")
    print(f"Peak URLLC Queue Backlog: {max(urllc_queues):.2f} kbits")
    print(f"Peak URLLC Latency: {max(urllc_latencies):.2f} ms (Deadline is 1.0 ms!)")
    print("=" * 65)
    print("CONCLUSION: Static slicing causes severe emergency packet latency!")
    print("This confirms the real-time market problem that our xApp will solve.")

    # Save a verification plot
    plt.figure(figsize=(10, 4))
    plt.plot(urllc_latencies, label="URLLC Latency (Static Slicing)", color="red", linewidth=2)
    plt.axhline(y=1.0, color="black", linestyle="--", label="3GPP URLLC SLA Deadline (1.0 ms)")
    plt.axvspan(40, 45, color='orange', alpha=0.3, label="Emergency Burst Period")
    plt.title("Failure of Traditional Static Slicing during 5G Traffic Bursts")
    plt.xlabel("Time Step (10 ms slots)")
    plt.ylabel("Latency (ms)")
    plt.grid(True, linestyle=":", alpha=0.6)
    plt.legend()
    plt.tight_layout()
    plt.savefig("static_slicing_failure.png", dpi=200)
    print("Generated verification graph: 'static_slicing_failure.png'")

if __name__ == "__main__":
    run_test_simulation()
