classdef ORANEnv < handle
    % ORANENV O-RAN Near-RT RIC Reinforcement Learning Environment
    % Course: AC4602 AI-Enabled 5G Communication Systems (Theory Cum Project)
    % Project: GHARIAL-E2 (Zero-Trust Safe-DRL O-RAN Slicing xApp)
    %
    % Integrates all 3 core pillars:
    %   1. SliceTrafficGenerator (5G 100-PRB Radio & Queues)
    %   2. MemristorSecurity     (Zero-Trust E2 PUF + TRNG Authentication)
    %   3. SafetyShield          (Deterministic <1.0 ms Latency Guardrail)
    
    properties
        Sim                 % SliceTrafficGenerator instance
        Shield              % SafetyShield instance
        GNBSecurity         % MemristorSecurity at gNodeB (transmitter)
        RICGateway          % MemristorSecurity at Near-RT RIC (verifier)
        RegisteredPUFKey    % Authentic 64-bit PUF key registered at RIC
        
        UseShield           % true = Safe-DRL (GHARIAL-E2), false = Unshielded DRL
        EpisodeLength       % Number of 10ms slots per episode (default: 100)
        CurrentStep         % Current time slot in episode
        LastArrivals        % Last observed traffic arrivals
        TotalInterventions  % Shield interventions in current episode
        TotalSLABreaches    % URLLC SLA breaches in current episode
        TotalAuthPasses     % Authenticated E2 packets in current episode
    end
    
    methods
        function obj = ORANEnv(useShield, episodeLength)
            if nargin < 1, useShield = true; end
            if nargin < 2, episodeLength = 100; end
            
            obj.UseShield = useShield;
            obj.EpisodeLength = episodeLength;
            
            obj.Sim = SliceTrafficGenerator(100, 10.0);
            obj.Shield = SafetyShield(100, 10.0, 80.0);
            obj.GNBSecurity = MemristorSecurity(42);
            obj.RICGateway = MemristorSecurity(99);
            obj.RegisteredPUFKey = obj.GNBSecurity.DevicePUFKey;
            
            obj.reset();
        end
        
        function state = reset(obj)
            % Reset environment at start of each training/testing episode
            obj.Sim = SliceTrafficGenerator(100, 10.0);
            obj.Shield.InterventionCount = 0;
            obj.RICGateway.UsedNonces = containers.Map('KeyType', 'char', 'ValueType', 'double');
            
            obj.CurrentStep = 0;
            obj.LastArrivals = struct('eMBB', 400.0, 'URLLC', 40.0, 'mMTC', 180.0);
            obj.TotalInterventions = 0;
            obj.TotalSLABreaches = 0;
            obj.TotalAuthPasses = 0;
            
            state = obj.getState();
        end
        
        function state = getState(obj)
            % Normalized 4D Observation Vector S_t:
            % [Q_eMBB, Q_URLLC, Q_mMTC, Last_URLLC_Arrival]
            qE = min(obj.Sim.Queues.eMBB / 2000.0, 2.0);
            qU = min(obj.Sim.Queues.URLLC / 2000.0, 2.0);
            qM = min(obj.Sim.Queues.mMTC / 1000.0, 2.0);
            aU = min(obj.LastArrivals.URLLC / 2000.0, 2.0);
            state = [qE; qU; qM; aU];
        end
        
        function [nextState, reward, isDone, info] = step(obj, actionWeights)
            % Execute one 10 ms O-RAN Near-RT RIC control cycle
            % actionWeights: 3x1 probability vector summing to 1.0 [w_eMBB; w_URLLC; w_mMTC]
            obj.CurrentStep = obj.CurrentStep + 1;
            
            % 1. Enqueue incoming 5G packet arrivals into buffer
            isBurst = (obj.CurrentStep >= 40 && obj.CurrentStep <= 45);
            arrivals = obj.Sim.enqueueArrivals(isBurst);
            
            % 2. Zero-Trust E2 Telemetry Signing & Verification (Memristor PUF + TRNG)
            telemetry.Queues = obj.Sim.Queues;
            e2Packet = obj.GNBSecurity.signTelemetry(telemetry);
            [isValid, ~] = obj.RICGateway.verifyE2Message(e2Packet, obj.RegisteredPUFKey);
            if isValid
                obj.TotalAuthPasses = obj.TotalAuthPasses + 1;
            else
                error('E2 Security Verification Failed!');
            end
            
            % 2. Convert AI policy weights into integer PRBs summing to 100
            actionWeights = max(actionWeights(:), 0.05); % Ensure positive weights
            actionWeights = actionWeights / sum(actionWeights);
            
            pEMBB  = max(5, round(actionWeights(1) * 100));
            pURLLC = max(5, round(actionWeights(2) * 100));
            pMMTC  = max(5, 100 - pEMBB - pURLLC);
            if pMMTC < 5
                diff = 5 - pMMTC;
                pMMTC = 5;
                pEMBB = max(5, pEMBB - diff);
            end
            
            proposedAlloc = struct('eMBB', pEMBB, 'URLLC', pURLLC, 'mMTC', pMMTC);
            
            % 3. Apply Deterministic Safety Shield (if enabled)
            wasIntercepted = false;
            if obj.UseShield
                [finalAlloc, wasIntercepted] = obj.Shield.enforceSafety(proposedAlloc, obj.Sim.Queues);
                if wasIntercepted
                    obj.TotalInterventions = obj.TotalInterventions + 1;
                end
            else
                finalAlloc = proposedAlloc;
            end
            
            % 4. Transmit buffered packets with guaranteed safe allocation
            simRes = obj.Sim.transmit(finalAlloc, arrivals);
            obj.LastArrivals = simRes.Arrivals;
            
            if simRes.SLAViolations.URLLC
                obj.TotalSLABreaches = obj.TotalSLABreaches + 1;
            end
            
            % 5. Compute Multi-Objective Reward R_t
            % Reward high eMBB + mMTC throughput, penalize latency & shield interventions
            throughputScore = (simRes.Transmitted.eMBB / 800.0) + 0.3 * (simRes.Transmitted.mMTC / 300.0);
            latencyPenalty  = 0.0;
            if simRes.SLAViolations.URLLC
                latencyPenalty = 10.0 + simRes.LatenciesMs.URLLC;
            end
            shieldPenalty = 0.0;
            if wasIntercepted
                shieldPenalty = 1.5; % Gentle penalty teaching AI to avoid unsafe actions
            end
            
            reward = throughputScore - latencyPenalty - shieldPenalty;
            
            % 6. Next state & termination
            nextState = obj.getState();
            isDone = (obj.CurrentStep >= obj.EpisodeLength);
            
            info.SimResult = simRes;
            info.ProposedAlloc = proposedAlloc;
            info.FinalAlloc = finalAlloc;
            info.WasIntercepted = wasIntercepted;
        end
    end
end
