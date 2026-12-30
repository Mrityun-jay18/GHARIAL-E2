classdef SafetyShield < handle
    % SAFETYSHIELD Deterministic Mathematical Guardrail for 5G Slicing
    % Course: AC4602 AI-Enabled 5G Communication Systems (Theory Cum Project)
    % Project: GHARIAL-E2 (Zero-Trust Safe-DRL O-RAN Slicing xApp)
    % Department of ECE (Advanced Communication Technology), CIT - Anna University
    %
    % Purpose: Enforces 3GPP URLLC Latency <= 1.0 ms by mathematically projecting
    % proposed PRB allocations into a provably safe polytope.
    
    properties
        TotalPRBs           % Total available 5G PRBs (100)
        TimeStepMs          % Scheduling period (10 ms)
        BitsPerPRBPerMs     % Capacity per PRB per ms (~8.0 kbits/ms)
        URLLCDeadlineMs     % Strict SLA threshold (1.0 ms)
        MinPRBPerSlice      % Minimum PRBs reserved for eMBB and mMTC to prevent complete starvation
        InterventionCount   % Counter for how many times the shield intercepted
    end
    
    methods
        function obj = SafetyShield(totalPRBs, timeStepMs, bitsPerPRB)
            if nargin < 1, totalPRBs = 100; end
            if nargin < 2, timeStepMs = 10.0; end
            if nargin < 3, bitsPerPRB = 80.0; end
            
            obj.TotalPRBs = totalPRBs;
            obj.TimeStepMs = timeStepMs;
            % 80 kbits per 10 ms = 8.0 kbits per ms per PRB
            obj.BitsPerPRBPerMs = bitsPerPRB / timeStepMs;
            obj.URLLCDeadlineMs = 1.0; % 1.0 ms strict 3GPP deadline
            obj.MinPRBPerSlice = 5;    % Reserve at least 5 PRBs for eMBB/mMTC
            obj.InterventionCount = 0;
        end
        
        function [safeAllocation, wasIntercepted] = enforceSafety(obj, proposedAllocation, currentQueues)
            % Evaluates proposed allocation against current queue backlog.
            % proposedAllocation: struct('eMBB', p1, 'URLLC', p2, 'mMTC', p3)
            % currentQueues: struct('eMBB', q1, 'URLLC', q2, 'mMTC', q3) in kbits
            
            urllcQueue = currentQueues.URLLC;
            proposedURLLCPRB = proposedAllocation.URLLC;
            
            % 1. Calculate analytical minimum PRBs required for <= 1.0 ms latency:
            % N_min = ceil( Queue / (Capacity_per_PRB_per_ms * Deadline_ms) )
            if urllcQueue > 0
                nMinURLLC = ceil(urllcQueue / (obj.BitsPerPRBPerMs * obj.URLLCDeadlineMs));
            else
                nMinURLLC = obj.MinPRBPerSlice;
            end
            
            % Cap maximum allowed PRBs so eMBB and mMTC have at least minimum baseline
            maxAllowedURLLC = obj.TotalPRBs - (2 * obj.MinPRBPerSlice);
            nMinURLLC = min(nMinURLLC, maxAllowedURLLC);
            
            % 2. Safety Check: Did the proposed allocation violate the minimum requirement?
            if proposedURLLCPRB < nMinURLLC
                % INTERVENTION TRIGGERED!
                obj.InterventionCount = obj.InterventionCount + 1;
                wasIntercepted = true;
                
                % Enforce safe URLLC PRBs
                safeURLLC = nMinURLLC;
                prbDeficit = safeURLLC - proposedURLLCPRB;
                
                % Deduct the deficit proportionally from eMBB and mMTC
                otherPRBs = proposedAllocation.eMBB + proposedAllocation.mMTC;
                if otherPRBs > 0
                    ratioEMBB = proposedAllocation.eMBB / otherPRBs;
                    ratioMMTC = proposedAllocation.mMTC / otherPRBs;
                else
                    ratioEMBB = 0.5;
                    ratioMMTC = 0.5;
                end
                
                safeEMBB = max(obj.MinPRBPerSlice, round(proposedAllocation.eMBB - (prbDeficit * ratioEMBB)));
                safeMMTC = max(obj.MinPRBPerSlice, round(proposedAllocation.mMTC - (prbDeficit * ratioMMTC)));
                
                % Ensure sum exactly equals TotalPRBs (100)
                currentSum = safeEMBB + safeURLLC + safeMMTC;
                diff = obj.TotalPRBs - currentSum;
                safeEMBB = safeEMBB + diff; % Balance remainder onto eMBB
                
                safeAllocation = struct('eMBB', safeEMBB, 'URLLC', safeURLLC, 'mMTC', safeMMTC);
            else
                % Action is already safe; pass through unchanged
                wasIntercepted = false;
                safeAllocation = proposedAllocation;
            end
        end
    end
end
