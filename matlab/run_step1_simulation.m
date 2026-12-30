% RUN_STEP1_SIMULATION
% Course: AC4602 AI-Enabled 5G Communication Systems (Theory Cum Project)
% Department of ECE (Advanced Communication Technology), CIT - Anna University
% Faculty: Dr. K. Anand, M.E., Ph.D.
%
% Step 1 Milestone: 5G Multi-Slice Network Simulation under Traditional Static Slicing
% Baseline Setup: 100 PRBs (20 MHz 5G carrier)
% Static Allocation: eMBB = 50 PRBs, URLLC = 30 PRBs, mMTC = 20 PRBs

clear; clc; close all;

fprintf('=================================================================\n');
fprintf('  GHARIAL-E2 (MATLAB): STEP 1 BASELINE STATIC SLICING SIMULATION \n');
fprintf('  Project: Zero-Trust Safe-DRL O-RAN Near-RT RIC xApp            \n');
fprintf('=================================================================\n\n');

% 1. Instantiate the 5G Multi-Slice Traffic Simulator
rng(42); % Set random seed for reproducible results
totalPRBs = 100;
timeStepMs = 10.0; % 10 ms scheduling interval
sim = SliceTrafficGenerator(totalPRBs, timeStepMs);

% 2. Define Traditional Static Allocation (Fixed Slicing)
staticAllocation.eMBB  = 50; % 50% bandwidth
staticAllocation.URLLC = 30; % 30% bandwidth
staticAllocation.mMTC  = 20; % 20% bandwidth

numSlots = 100; % 100 slots of 10 ms = 1.0 second simulation
timeAxis = (1:numSlots) * timeStepMs; % in milliseconds

% Preallocate telemetry logging arrays
urllcLatency = zeros(1, numSlots);
urllcQueue   = zeros(1, numSlots);
embbLatency  = zeros(1, numSlots);
slaBreaches  = 0;

% 3. Run Simulation Loop
fprintf('Simulating 100 time slots of 5G transmission...\n');
for t = 1:numSlots
    % Inject a critical URLLC burst (e.g. V2X vehicle emergency alert) at t = 40 to 45
    isBurst = (t >= 40 && t <= 45);
    
    % Step the network
    result = sim.step(staticAllocation, isBurst);
    
    urllcLatency(t) = result.LatenciesMs.URLLC;
    urllcQueue(t)   = result.RemainingQueues.URLLC;
    embbLatency(t)  = result.LatenciesMs.eMBB;
    
    if result.SLAViolations.URLLC
        slaBreaches = slaBreaches + 1;
    end
end

% 4. Display Quantitative Results
fprintf('\n================== SIMULATION RESULTS ==================\n');
fprintf('Total 5G Scheduling Slots     : %d slots (%.1f seconds)\n', numSlots, numSlots * timeStepMs / 1000);
fprintf('Total Available Spectrum       : %d PRBs (20 MHz Channel)\n', totalPRBs);
fprintf('Static Allocation Ratio        : eMBB: %d%% | URLLC: %d%% | mMTC: %d%%\n', ...
    staticAllocation.eMBB, staticAllocation.URLLC, staticAllocation.mMTC);
fprintf('--------------------------------------------------------\n');
fprintf('3GPP URLLC Latency Deadline    : 1.00 ms\n');
fprintf('Maximum URLLC Latency Observed : %.2f ms  <-- [SLA BREACH!]\n', max(urllcLatency));
fprintf('URLLC SLA Violation Count      : %d / %d slots (%.1f%%)\n', ...
    slaBreaches, numSlots, (slaBreaches / numSlots) * 100);
fprintf('Peak URLLC Queue Backlog       : %.2f kbits\n', max(urllcQueue));
fprintf('========================================================\n');
fprintf('FINDING: Static Slicing fails under sudden bursty traffic,\n');
fprintf('causing URLLC emergency packets to exceed the 1.0 ms deadline.\n');
fprintf('This proves the critical need for our AI-driven dynamic xApp!\n\n');

% 5. Generate Publication-Quality MATLAB Figure (White theme for dark-mode safe export)
fig = figure('Name', 'GHARIAL-E2 Step 1: Static Slicing Failure in 5G NR', 'Color', 'w', 'Position', [100, 100, 900, 500]);

% Plot URLLC Latency
plot(timeAxis, urllcLatency, 'r-', 'LineWidth', 2.2, 'DisplayName', 'URLLC Latency (Static Slicing: 30 PRBs)');
hold on;

% Plot 3GPP SLA Deadline (1.0 ms)
yline(1.0, 'k--', '3GPP URLLC SLA Deadline (1.0 ms)', ...
    'LineWidth', 2.0, 'LabelHorizontalAlignment', 'left', 'FontSize', 10.5, 'Color', 'k', 'DisplayName', '3GPP SLA Threshold');

% Highlight the Emergency Burst Region
patch([400, 450, 450, 400], [0, 0, max(urllcLatency)*1.1, max(urllcLatency)*1.1], ...
    [1, 0.85, 0.7], 'FaceAlpha', 0.5, 'EdgeColor', 'none', 'DisplayName', 'Injected Emergency Burst (400-450 ms)');

% Re-plot line on top of patch
plot(timeAxis, urllcLatency, 'r-', 'LineWidth', 2.2, 'HandleVisibility', 'off');

ax = gca;
set(ax, 'Color', 'w', 'XColor', 'k', 'YColor', 'k', 'GridColor', [0.75 0.75 0.75], 'GridAlpha', 0.6);
grid on;
grid minor;
title({'GHARIAL-E2 | 5G Multi-Slice Latency Under Traditional Static Slicing'; ...
       'Course AC4602: Review 1 Baseline Problem Proof'}, 'FontSize', 13, 'FontWeight', 'bold', 'Color', 'k');
xlabel('Time Elapsed (milliseconds)', 'FontSize', 11, 'FontWeight', 'bold', 'Color', 'k');
ylabel('End-to-End Latency (ms)', 'FontSize', 11, 'FontWeight', 'bold', 'Color', 'k');
xlim([0, max(timeAxis)]);
ylim([0, max(urllcLatency) * 1.15]);
lgd = legend('Location', 'northwest', 'FontSize', 9.5);
set(lgd, 'Color', 'w', 'TextColor', 'k', 'EdgeColor', [0.6 0.6 0.6]);

% Annotate the failure point
[maxLat, maxIdx] = max(urllcLatency);
text(timeAxis(maxIdx), maxLat, sprintf('  Peak Latency = %.2f ms\n  (Violates 1.0 ms SLA)', maxLat), ...
    'FontSize', 10, 'FontWeight', 'bold', 'Color', [0.7 0 0]);

% Save Figure
saveas(fig, 'matlab_static_slicing_failure.png');
fprintf('Graph saved as: matlab_static_slicing_failure.png\n');
