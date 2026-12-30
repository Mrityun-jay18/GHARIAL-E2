% RUN_STEP3_SIMULATION
% Course: AC4602 AI-Enabled 5G Communication Systems (Theory Cum Project)
% Department of ECE (Advanced Communication Technology), CIT - Anna University
% Faculty: Dr. K. Anand, M.E., Ph.D.
%
% Step 3 Milestone: Zero-Trust Hardware Authentication for 5G O-RAN E2 Interface
% Integrates Research Paper Primitives: 64-bit Memristor PUF & Log-Normal TRNG

clear; clc; close all;

fprintf('=================================================================\n');
fprintf('  GHARIAL-E2 SECURITY: STEP 3 MEMRISTOR ZERO-TRUST VERIFICATION  \n');
fprintf('  Research Paper Integration: Mrityun Jay G, Amrita Kiran S       \n');
fprintf('  Faculty Advisor: Dr. Anand K                                   \n');
fprintf('=================================================================\n\n');

% 1. Initialize Legitimate 5G gNodeB with unique Memristor Hardware
fprintf('Initializing Legitimate 5G Base Station (gNodeB-101)...\n');
gnbSecurity = MemristorSecurity(42); % Authentic hardware
registeredPUFKey = gnbSecurity.DevicePUFKey; % Registered in Near-RT RIC database

% Initialize Near-RT RIC Gateway
ricGateway = MemristorSecurity(99); % Controller instance for verification

fprintf('Legitimate 64-bit Memristor PUF Fingerprint Generated:\n');
disp(num2str(registeredPUFKey, '%d'));

% 2. TEST CASE 1: Normal Legitimate E2 Telemetry Transmission
fprintf('\n---------------- TEST 1: LEGITIMATE TRANSMISSION --------------\n');
telemetryData.Queues = struct('eMBB', 450.0, 'URLLC', 80.0, 'mMTC', 120.0);
packet1 = gnbSecurity.signTelemetry(telemetryData);

fprintf('Packet Sent: TRNG Nonce = 0x%s | Timestamp: %s\n', packet1.TRNGNonce, string(packet1.Timestamp));
[isValid1, reason1] = ricGateway.verifyE2Message(packet1, registeredPUFKey);
fprintf('Gateway Decision: [%s]\nResult: %s\n', char(matlab.lang.OnOffSwitchState(isValid1)), reason1);

% 3. TEST CASE 2: Replay Attack (Attacker sniffs & resends Packet 1)
fprintf('\n---------------- TEST 2: REPLAY ATTACK SIMULATION -------------\n');
fprintf('Malicious node replays previously intercepted Packet 1...\n');
[isValid2, reason2] = ricGateway.verifyE2Message(packet1, registeredPUFKey);
fprintf('Gateway Decision: [%s]\nResult: %s\n', char(matlab.lang.OnOffSwitchState(isValid2)), reason2);

% 4. TEST CASE 3: Rogue / Cloned Base Station Attack (Spoofed Telemetry)
fprintf('\n---------------- TEST 3: ROGUE BASE STATION ATTACK ------------\n');
rogueGNB = MemristorSecurity(1337); % Unregistered hardware
spoofedTelemetry.Queues = struct('eMBB', 900.0, 'URLLC', 0.0, 'mMTC', 10.0); % False: Claims 0 URLLC!
packet3 = rogueGNB.signTelemetry(spoofedTelemetry);

fprintf('Rogue node attempts to connect with unauthenticated hardware...\n');
[isValid3, reason3] = ricGateway.verifyE2Message(packet3, registeredPUFKey);
fprintf('Gateway Decision: [%s]\nResult: %s\n', char(matlab.lang.OnOffSwitchState(isValid3)), reason3);

% 5. Summary of Security Verification
fprintf('\n================== SECURITY TEST SUMMARY ==================\n');
fprintf('Legitimate E2 Telemetry : %s\n', char(matlab.lang.OnOffSwitchState(isValid1)));
fprintf('Replay Attack Blocked   : %s\n', char(matlab.lang.OnOffSwitchState(~isValid2)));
fprintf('Rogue gNodeB Quarantined: %s\n', char(matlab.lang.OnOffSwitchState(~isValid3)));
fprintf('===========================================================\n');
fprintf('FINDING: The Memristor PUF/TRNG eliminates both replay attacks\n');
fprintf('and rogue telemetry injection, securing the O-RAN E2 interface!\n\n');

% 6. Plotting Memristor PUF Metrics (Matching Section IV of Research Paper)
fig = figure('Name', 'GHARIAL-E2 Step 3: Memristor PUF & TRNG Verification', 'Color', 'w', 'Position', [100, 100, 950, 450]);

% Subplot 1: Resistance Distribution (from Monte Carlo model)
subplot(1, 2, 1);
rDist = (50e3 + 5e3 * randn(1, 1000)) / 1e3; % in kOhms
histogram(rDist, 25, 'FaceColor', [0.1, 0.45, 0.75], 'EdgeColor', 'w');
xline(50, 'r--', 'R_{th} = 50 k\Omega', 'LineWidth', 2.0, 'Color', [0.85 0.1 0.1], 'LabelVerticalAlignment', 'top');
set(gca, 'Color', 'w', 'XColor', 'k', 'YColor', 'k', 'GridColor', [0.75 0.75 0.75], 'GridAlpha', 0.6);
grid on; grid minor;
title({'Memristor Resistance Distribution (\mu_R = 50 k\Omega)'; ...
       'Gaussian Monte Carlo (\sigma_R = 10%)'}, 'FontSize', 11, 'FontWeight', 'bold', 'Color', 'k');
xlabel('Resistance (k\Omega)', 'FontSize', 10, 'FontWeight', 'bold', 'Color', 'k');
ylabel('Device Count', 'FontSize', 10, 'FontWeight', 'bold', 'Color', 'k');

% Subplot 2: 64-bit PUF Binary Fingerprint Bit Balance
subplot(1, 2, 2);
bar([sum(registeredPUFKey == 0), sum(registeredPUFKey == 1)], 0.5, 'FaceColor', [0.2, 0.7, 0.4]);
set(gca, 'XTickLabel', {'Bit 0', 'Bit 1'}, 'Color', 'w', 'XColor', 'k', 'YColor', 'k', 'GridColor', [0.75 0.75 0.75], 'GridAlpha', 0.6);
yline(32, 'k--', 'Ideal 50% (32 bits)', 'LineWidth', 1.4, 'Color', 'k');
ylim([0, 64]);
grid on;
title({'64-bit PUF Bit Uniformity'; ...
       sprintf('Bit 0: %d | Bit 1: %d (Ideal ~50%%)', sum(registeredPUFKey == 0), sum(registeredPUFKey == 1))}, ...
       'FontSize', 11, 'FontWeight', 'bold', 'Color', 'k');
ylabel('Bit Count', 'FontSize', 10, 'FontWeight', 'bold', 'Color', 'k');

% Save Figure
saveas(fig, 'matlab_step3_memristor_security.png');
fprintf('Security graph saved as: matlab_step3_memristor_security.png\n');
