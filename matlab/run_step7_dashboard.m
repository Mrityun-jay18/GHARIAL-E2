% RUN_STEP7_DASHBOARD
% Course: AC4602 AI-Enabled 5G Communication Systems (Theory Cum Project)
% Project: GHARIAL-E2 (Zero-Trust Safe-DRL O-RAN Slicing xApp)
%
% Step 7 Milestone (Model Viva & Final Demo):
%   Interactive Live Control Room Dashboard in MATLAB.
%   Allows real-time demonstration of:
%     - Dynamic 100-PRB Slicing (eMBB / URLLC / mMTC)
%     - Interactive Emergency Burst Injection
%     - Interactive Safety Shield ON/OFF Toggle
%     - Interactive Rogue Base Station / Replay Cyberattack Simulation

function run_step7_dashboard()
    clc; close all;
    
    % Ensure trained model exists
    if ~isfile('trained_xapp_model.mat')
        fprintf('Training AI model first...\n');
        run('run_step4_5_train_xapp.m');
        close all;
    end
    model = load('trained_xapp_model.mat', 'W', 'b');
    W = model.W;
    b = model.b;
    
    % Initialize Environment
    env = ORANEnv(true, 10000);
    state = env.reset();
    
    % Shared UI state
    uiState.Running = true;
    uiState.InjectBurst = false;
    uiState.LaunchAttack = false;
    uiState.ShieldEnabled = true;
    uiState.AlertHoldSlots = 0; % Keeps red attack alert visible ~1.5s
    uiState.AlertMessage = '';
    
    % Create Main Dashboard Figure
    fig = figure('Name', 'GHARIAL-E2: Live O-RAN Near-RT RIC Control Dashboard', ...
        'Color', [0.96, 0.97, 0.98], 'Position', [80, 60, 1150, 680], ...
        'NumberTitle', 'off', 'CloseRequestFcn', @onClose);
    
    % Header Title
    uicontrol(fig, 'Style', 'text', 'Position', [20, 635, 1110, 35], ...
        'String', 'GHARIAL-E2 | Live Zero-Trust Safe-DRL O-RAN Slicing Controller (AC4602)', ...
        'FontSize', 14, 'FontWeight', 'bold', 'BackgroundColor', [0.12, 0.30, 0.47], ...
        'ForegroundColor', 'w');
    
    % Control Panel Buttons
    uicontrol(fig, 'Style', 'pushbutton', 'Position', [30, 580, 220, 40], ...
        'String', 'Inject URLLC Emergency Burst', 'FontSize', 10, 'FontWeight', 'bold', ...
        'BackgroundColor', [0.95, 0.45, 0.2], 'ForegroundColor', 'w', ...
        'Callback', @onBurstClick);
    
    uicontrol(fig, 'Style', 'pushbutton', 'Position', [270, 580, 230, 40], ...
        'String', 'Simulate Rogue / Replay Attack', 'FontSize', 10, 'FontWeight', 'bold', ...
        'BackgroundColor', [0.55, 0.2, 0.65], 'ForegroundColor', 'w', ...
        'Callback', @onAttackClick);
    
    shieldBtn = uicontrol(fig, 'Style', 'togglebutton', 'Position', [520, 580, 220, 40], ...
        'String', 'Safety Shield: ON (Safe-DRL)', 'Value', 1, 'FontSize', 10, 'FontWeight', 'bold', ...
        'BackgroundColor', [0.15, 0.65, 0.3], 'ForegroundColor', 'w', ...
        'Callback', @onShieldToggle);
    
    uicontrol(fig, 'Style', 'pushbutton', 'Position', [970, 580, 140, 40], ...
        'String', 'Stop Demo', 'FontSize', 10, 'FontWeight', 'bold', ...
        'BackgroundColor', [0.8, 0.2, 0.2], 'ForegroundColor', 'w', ...
        'Callback', @onClose);
    
    % Status Banner
    statusTxt = uicontrol(fig, 'Style', 'text', 'Position', [30, 535, 1080, 30], ...
        'String', 'STATUS: Normal Operation | Memristor PUF Auth: VERIFIED | URLLC Latency < 1.0 ms', ...
        'FontSize', 10.5, 'FontWeight', 'bold', 'BackgroundColor', [0.88, 0.96, 0.90], ...
        'ForegroundColor', [0.05, 0.4, 0.15], 'HorizontalAlignment', 'left');
    
    % Axes 1: Real-Time URLLC Latency (white background for dark-mode safe readability)
    ax1 = axes('Parent', fig, 'Position', [0.07, 0.12, 0.50, 0.58], ...
        'Color', 'w', 'XColor', 'k', 'YColor', 'k', 'GridColor', [0.75 0.75 0.75]);
    grid(ax1, 'on'); hold(ax1, 'on');
    title(ax1, 'Real-Time URLLC Latency (3GPP SLA Limit = 1.0 ms)', 'FontSize', 11, 'FontWeight', 'bold', 'Color', 'k');
    xlabel(ax1, 'Scheduling Slot (10 ms each)', 'Color', 'k');
    ylabel(ax1, 'Latency (ms)', 'Color', 'k');
    ylim(ax1, [0, 12]);
    yline(ax1, 1.0, 'k--', '1.0 ms SLA Limit', 'LineWidth', 1.8, 'Color', 'k');
    latLine = plot(ax1, nan, nan, 'b-', 'LineWidth', 2.2);
    
    % Axes 2: Live 100-PRB Allocation Bar
    ax2 = axes('Parent', fig, 'Position', [0.64, 0.44, 0.32, 0.26], ...
        'Color', 'w', 'XColor', 'k', 'YColor', 'k', 'GridColor', [0.75 0.75 0.75]);
    prbBar = bar(ax2, [50, 30, 20], 0.55);
    prbBar.FaceColor = 'flat';
    prbBar.CData(1,:) = [0.2, 0.5, 0.85];
    prbBar.CData(2,:) = [0.9, 0.3, 0.25];
    prbBar.CData(3,:) = [0.2, 0.7, 0.4];
    set(ax2, 'XTickLabel', {'eMBB', 'URLLC', 'mMTC'});
    ylim(ax2, [0, 100]);
    grid(ax2, 'on');
    title(ax2, 'Live 100-PRB Dynamic Split', 'FontSize', 11, 'FontWeight', 'bold', 'Color', 'k');
    ylabel(ax2, 'Allocated PRBs', 'Color', 'k');
    
    % Live Security & Shield Event Log Box
    logBox = uicontrol(fig, 'Style', 'listbox', 'Position', [735, 70, 375, 190], ...
        'String', {'[INIT] GHARIAL-E2 Near-RT RIC Started.', '[AUTH] 64-bit Memristor PUF Loaded.'}, ...
        'FontSize', 9, 'BackgroundColor', 'w', 'ForegroundColor', 'k');
    
    % Buffers for plotting
    windowLen = 60;
    latHistory = nan(1, windowLen);
    tIdx = 0;
    rogueNode = MemristorSecurity(1337);
    
    % Main Real-Time Loop
    while uiState.Running && ishandle(fig)
        tIdx = tIdx + 1;
        
        % 1. Handle Cyberattack Simulation
        if uiState.LaunchAttack
            uiState.LaunchAttack = false;
            fakeTel.Queues = struct('eMBB', 900, 'URLLC', 0, 'mMTC', 10);
            roguePkt = rogueNode.signTelemetry(fakeTel);
            [ok, reason] = env.RICGateway.verifyE2Message(roguePkt, env.RegisteredPUFKey);
            if ~ok
                shortMsg = sprintf('BLOCKED: Rogue gNodeB (HD=%.1f%%)', ...
                    sum(roguePkt.PUFSignature ~= env.RegisteredPUFKey) / 64 * 100);
                addLog(sprintf('[t=%d] %s', tIdx, shortMsg));
                uiState.AlertHoldSlots = 12;
                uiState.AlertMessage = sprintf('ALERT [Slot %d]: %s — Telemetry Quarantined!', tIdx, shortMsg);
            end
        else
            % Normal Zero-Trust Verification
            telemetry.Queues = env.Sim.Queues;
            pkt = env.GNBSecurity.signTelemetry(telemetry);
            env.RICGateway.verifyE2Message(pkt, env.RegisteredPUFKey);
        end
        
        % 2. Enqueue Incoming Packets (including live Burst if clicked)
        burstNow = uiState.InjectBurst;
        if uiState.InjectBurst
            uiState.InjectBurst = false; % 1-slot heavy burst trigger
            addLog(sprintf('[t=%d] EMERGENCY BURST INJECTED!', tIdx));
        end
        arrivals = env.Sim.enqueueArrivals(burstNow);
        
        % 3. AI Policy Inference
        logits = W * state + b;
        w = exp(logits - max(logits)) / sum(exp(logits - max(logits)));
        pE = max(5, round(w(1)*100));
        pU = max(5, round(w(2)*100));
        pM = max(5, 100 - pE - pU);
        proposed = struct('eMBB', pE, 'URLLC', pU, 'mMTC', pM);
        
        % 4. Apply or Bypass Safety Shield
        wasInt = false;
        if uiState.ShieldEnabled
            [finalAlloc, wasInt] = env.Shield.enforceSafety(proposed, env.Sim.Queues);
        else
            finalAlloc = proposed;
        end
        
        % 5. Transmit Buffered Packets
        res = env.Sim.transmit(finalAlloc, arrivals);
        env.LastArrivals = res.Arrivals;
        state = env.getState();
        
        curLat = res.LatenciesMs.URLLC;
        latHistory = [latHistory(2:end), curLat];
        
        if wasInt
            addLog(sprintf('[t=%d] SHIELD: URLLC %d->%d PRBs (%.2fms)', ...
                tIdx, proposed.URLLC, finalAlloc.URLLC, curLat));
        end
        
        % Update Plots
        xData = max(1, tIdx - windowLen + 1) : tIdx;
        if tIdx < windowLen
            set(latLine, 'XData', 1:windowLen, 'YData', latHistory);
            xlim(ax1, [1, windowLen]);
        else
            set(latLine, 'XData', xData, 'YData', latHistory);
            xlim(ax1, [xData(1), xData(end)]);
        end
        
        set(prbBar, 'YData', [finalAlloc.eMBB, finalAlloc.URLLC, finalAlloc.mMTC]);
        
        if uiState.AlertHoldSlots > 0
            uiState.AlertHoldSlots = uiState.AlertHoldSlots - 1;
            set(statusTxt, 'String', uiState.AlertMessage, ...
                'BackgroundColor', [0.98, 0.85, 0.85], 'ForegroundColor', [0.7, 0.0, 0.0]);
        elseif curLat > 1.0
            set(statusTxt, 'String', sprintf('Slot %d | SLA VIOLATION! URLLC Latency: %.2f ms (> 1.0 ms!)', tIdx, curLat), ...
                'BackgroundColor', [0.98, 0.85, 0.85], 'ForegroundColor', [0.7, 0.0, 0.0]);
        else
            set(statusTxt, 'String', sprintf('Slot %d | Memristor PUF: VERIFIED | URLLC Latency: %.2f ms (SLA MET)', tIdx, curLat), ...
                'BackgroundColor', [0.88, 0.96, 0.90], 'ForegroundColor', [0.05, 0.4, 0.15]);
        end
        
        drawnow;
        pause(0.12);
    end
    
    % Callbacks
    function onBurstClick(~, ~)
        uiState.InjectBurst = true;
    end
    function onAttackClick(~, ~)
        uiState.LaunchAttack = true;
    end
    function onShieldToggle(src, ~)
        uiState.ShieldEnabled = logical(get(src, 'Value'));
        if uiState.ShieldEnabled
            set(src, 'String', 'Safety Shield: ON (Safe-DRL)', 'BackgroundColor', [0.15, 0.65, 0.3]);
            addLog('[CTRL] Deterministic Safety Shield ENABLED.');
        else
            set(src, 'String', 'Safety Shield: OFF (Pure DRL)', 'BackgroundColor', [0.85, 0.5, 0.1]);
            addLog('[WARN] Safety Shield DISABLED! Latency unguarded!');
        end
    end
    function addLog(msg)
        curLogs = get(logBox, 'String');
        newLogs = [{msg}; curLogs];
        if numel(newLogs) > 30, newLogs = newLogs(1:30); end
        set(logBox, 'String', newLogs);
    end
    function onClose(~, ~)
        uiState.Running = false;
        delete(fig);
    end
end
