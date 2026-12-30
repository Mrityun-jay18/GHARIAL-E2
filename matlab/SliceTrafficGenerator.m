classdef SliceTrafficGenerator < handle
    % SLICETRAFFICGENERATOR Simulates 5G NR multi-slice traffic and queue dynamics
    % Course: AC4602 AI-Enabled 5G Communication Systems (Theory Cum Project)
    % Project: GHARIAL-E2 (Zero-Trust Safe-DRL O-RAN Slicing xApp)
    % Department of ECE (Advanced Communication Technology), CIT - Anna University
    
    properties
        TotalPRBs       % Total 5G Physical Resource Blocks (100 PRBs = 20 MHz carrier)
        TimeStepMs      % O-RAN Near-RT RIC scheduling period (10 ms)
        BitsPerPRB      % Transmission capacity in kbits per PRB per 10 ms slot (~80 kbits)
        Queues          % Current queue backlog in Kilobits [eMBB, URLLC, mMTC]
        Deadlines       % Latency constraints in ms [eMBB=50ms, URLLC=1.0ms, mMTC=500ms]
    end
    
    methods
        function obj = SliceTrafficGenerator(totalPRBs, timeStepMs)
            if nargin < 1, totalPRBs = 100; end
            if nargin < 2, timeStepMs = 10.0; end
            
            obj.TotalPRBs = totalPRBs;
            obj.TimeStepMs = timeStepMs;
            obj.BitsPerPRB = 80.0; % ~8 Mbps per PRB (64-QAM/256-QAM average in 5G NR)
            
            % Initialize queues: [eMBB, URLLC, mMTC] in kbits
            obj.Queues = struct('eMBB', 0.0, 'URLLC', 0.0, 'mMTC', 0.0);
            
            % 3GPP Release 18 SLA Latency Constraints (ms)
            obj.Deadlines = struct('eMBB', 50.0, 'URLLC', 1.0, 'mMTC', 500.0);
        end
        
        function arrivals = generateIncomingTraffic(obj, burstURLLC)
            % Generate incoming traffic in Kilobits for the 10 ms interval
            if nargin < 2, burstURLLC = false; end
            
            % 1. eMBB: Video streaming / large downloads (Average 40 Mbps load)
            lam_embb = (40.0 * 1000.0) * (obj.TimeStepMs / 1000.0); % 400 kbits/10ms
            embb_kbits = obj.samplePoisson(lam_embb);
            
            % 2. URLLC: Emergency packets with strict < 1.0 ms deadline
            if burstURLLC || (rand() < 0.08) % 8% probability of emergency event
                % Heavy-tailed burst capped at realistic 5G emergency peak (5200 kbits)
                urllc_kbits = min(5200.0, 300.0 + (1.0 / (rand()^(1/1.5))) * 600.0);
            else
                % Normal background heartbeat telemetry
                urllc_kbits = obj.samplePoisson(40.0);
            end
            
            % 3. mMTC: Smart city periodic sensor pings
            num_devices = obj.samplePoisson(120);
            mmtc_kbits = num_devices * 1.5; % 1.5 kbits per sensor
            
            arrivals = struct('eMBB', embb_kbits, 'URLLC', urllc_kbits, 'mMTC', mmtc_kbits);
        end
        
        function arrivals = enqueueArrivals(obj, burstURLLC)
            % Add incoming packets into the radio buffer before scheduling
            if nargin < 2, burstURLLC = false; end
            arrivals = obj.generateIncomingTraffic(burstURLLC);
            obj.Queues.eMBB  = obj.Queues.eMBB  + arrivals.eMBB;
            obj.Queues.URLLC = obj.Queues.URLLC + arrivals.URLLC;
            obj.Queues.mMTC  = obj.Queues.mMTC  + arrivals.mMTC;
        end
        
        function result = transmit(obj, prbAllocation, arrivals)
            % Transmit buffered packets using the allocated PRBs
            if nargin < 3
                arrivals = struct('eMBB', 0, 'URLLC', 0, 'mMTC', 0);
            end
            
            % 2. Calculate service capacity from allocated PRBs
            cap_embb  = prbAllocation.eMBB  * obj.BitsPerPRB;
            cap_urllc = prbAllocation.URLLC * obj.BitsPerPRB;
            cap_mmtc  = prbAllocation.mMTC  * obj.BitsPerPRB;
            
            % 3. Transmit packets
            tx_embb  = min(obj.Queues.eMBB,  cap_embb);
            tx_urllc = min(obj.Queues.URLLC, cap_urllc);
            tx_mmtc  = min(obj.Queues.mMTC,  cap_mmtc);
            
            obj.Queues.eMBB  = obj.Queues.eMBB  - tx_embb;
            obj.Queues.URLLC = obj.Queues.URLLC - tx_urllc;
            obj.Queues.mMTC  = obj.Queues.mMTC  - tx_mmtc;
            
            % 4. Calculate estimated latency (ms) = Queue / ServiceRate
            rate_embb  = (cap_embb  / obj.TimeStepMs) + 1e-6;
            rate_urllc = (cap_urllc / obj.TimeStepMs) + 1e-6;
            rate_mmtc  = (cap_mmtc  / obj.TimeStepMs) + 1e-6;
            
            lat_embb  = obj.Queues.eMBB  / rate_embb;
            lat_urllc = obj.Queues.URLLC / rate_urllc;
            lat_mmtc  = obj.Queues.mMTC  / rate_mmtc;
            
            % Package results
            result.Arrivals = arrivals;
            result.AllocatedPRBs = prbAllocation;
            result.Transmitted = struct('eMBB', tx_embb, 'URLLC', tx_urllc, 'mMTC', tx_mmtc);
            result.RemainingQueues = obj.Queues;
            result.LatenciesMs = struct('eMBB', lat_embb, 'URLLC', lat_urllc, 'mMTC', lat_mmtc);
            result.SLAViolations = struct(...
                'eMBB',  lat_embb  > obj.Deadlines.eMBB, ...
                'URLLC', lat_urllc > obj.Deadlines.URLLC, ...
                'mMTC',  lat_mmtc  > obj.Deadlines.mMTC);
        end
        
        function result = step(obj, prbAllocation, burstURLLC)
            % Execute one 10 ms scheduling cycle (enqueue + transmit)
            if nargin < 3, burstURLLC = false; end
            arrivals = obj.enqueueArrivals(burstURLLC);
            result = obj.transmit(prbAllocation, arrivals);
        end
    end
    
    methods (Access = private)
        function k = samplePoisson(~, lambda)
            % Native Poisson sampler (works even without Statistics Toolbox)
            if lambda <= 0
                k = 0;
                return;
            end
            if lambda < 30
                L = exp(-lambda);
                p = 1.0;
                k = 0;
                while p > L
                    k = k + 1;
                    p = p * rand();
                end
                k = max(0, k - 1);
            else
                % Gaussian approximation for large lambda
                k = max(0, round(lambda + sqrt(lambda) * randn()));
            end
        end
    end
end
