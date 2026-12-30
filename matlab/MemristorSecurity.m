classdef MemristorSecurity < handle
    % MEMRISTORSECURITY Hardware Security Primitives (PUF & TRNG) for GHARIAL-E2
    % Direct Implementation of Behavioral Model from Published Research Paper:
    % "Simulation Framework for Memristor-Based Hardware Security Primitives: PUF and TRNG Analysis"
    % Authors: Mrityun Jay G, Amrita Kiran S, Dr. Ezhilarasi P, Dr. Anand K
    % Department of ECE (Advanced Communication Technology), CIT - Anna University
    
    properties
        ArraySize           % N = 64 memristor elements (from paper)
        MeanR               % mu_R = 50 kOhm (from paper Table 3)
        StdR                % sigma_R = 5 kOhm (10% CV from paper Table 3)
        R_th                % R_th = 50 kOhm binarization threshold
        DevicePUFKey        % 64-bit unique hardware response vector
        UsedNonces          % Hash set / list of used nonces to detect replay attacks
    end
    
    methods
        function obj = MemristorSecurity(seed)
            if nargin < 1, seed = 42; end
            rng(seed);
            
            obj.ArraySize = 64;
            obj.MeanR     = 50e3; % 50 kOhm
            obj.StdR      = 5e3;  % 5 kOhm
            obj.R_th      = 50e3; % 50 kOhm
            obj.UsedNonces = containers.Map('KeyType', 'char', 'ValueType', 'double');
            
            % Generate the 64-bit hardware fingerprint (from Section III-iii of paper):
            % R_array = 50e3 + 5e3 * randn(1, 64);
            % bits = double(R_array >= 50e3);
            rArray = obj.MeanR + obj.StdR * randn(1, obj.ArraySize);
            obj.DevicePUFKey = double(rArray >= obj.R_th);
        end
        
        function nonceHex = generateTRNGNonce(obj)
            % Generates a high-entropy 32-bit random nonce using log-normal switching time
            % Based on Section III-iv of paper: t_sw ~ LogNormal(mu_t, sigma_t)
            mu_t = 2.0;
            sigma_t = 0.5;
            
            % Generate 32 bits from 32 memristor switching cycles (core MATLAB log-normal)
            t_sw = exp(mu_t + sigma_t * randn(1, 32));
            t_median = exp(mu_t);
            trngBits = double(t_sw > t_median);
            
            % Convert 32 bits to hexadecimal string
            bitStr = num2str(trngBits, '%d');
            nonceHex = sprintf('%08X', bin2dec(bitStr));
        end
        
        function packet = signTelemetry(obj, rawTelemetry)
            % Signs an E2 telemetry message at the gNodeB before transmission
            % rawTelemetry: struct containing queue backlogs
            packet.Telemetry = rawTelemetry;
            packet.PUFSignature = obj.DevicePUFKey; % 64-bit device signature
            packet.TRNGNonce = obj.generateTRNGNonce(); % Fresh random nonce
            packet.Timestamp = datetime('now');
        end
        
        function [isValid, reason] = verifyE2Message(obj, packet, expectedPUFKey)
            % Zero-Trust Verification at Near-RT RIC Gateway
            
            % 1. Anti-Replay Check using Memristor TRNG Nonce
            if isKey(obj.UsedNonces, packet.TRNGNonce)
                isValid = false;
                reason = 'REPLAY ATTACK DETECTED: Nonce was previously used!';
                return;
            end
            
            % 2. PUF Hardware Fingerprint Verification
            % Calculate Hamming Distance between received signature and registered key
            bitMismatches = sum(packet.PUFSignature ~= expectedPUFKey);
            hammingDistance = (bitMismatches / obj.ArraySize) * 100.0; % Percentage
            
            % If HD > 5%, the device is an imposter / rogue base station
            if hammingDistance > 5.0
                isValid = false;
                reason = sprintf('AUTHENTICATION FAILED: Rogue gNodeB! (HD = %.1f%%)', hammingDistance);
                return;
            end
            
            % Passed all security gates: Record nonce as consumed
            obj.UsedNonces(packet.TRNGNonce) = 1;
            isValid = true;
            reason = 'AUTHENTICATED: Valid Memristor PUF & Fresh TRNG Nonce.';
        end
    end
end
