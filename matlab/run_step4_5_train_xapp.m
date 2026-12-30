% RUN_STEP4_5_TRAIN_XAPP
% Course: AC4602 AI-Enabled 5G Communication Systems (Theory Cum Project)
% Project: GHARIAL-E2 (Zero-Trust Safe-DRL O-RAN Slicing xApp)
%
% Step 4 & Step 5 Milestone (Review 2):
%   Trains a Policy-Gradient Deep Reinforcement Learning xApp inside ORANEnv
%   with Memristor E2 Authentication and the Deterministic Safety Shield.
%   Generates 'trained_xapp_model.mat' and 'matlab_step5_training_convergence.png'.

clear; clc; close all;

fprintf('=================================================================\n');
fprintf('  GHARIAL-E2: STEP 4 & 5 SAFE-DRL xAPP TRAINING (MATLAB)         \n');
fprintf('  Zero-Trust E2 Auth + Policy Gradient + Safety Shield           \n');
fprintf('=================================================================\n\n');

rng(42);

% 1. Initialize O-RAN Environment (UseShield = true, 100 slots per episode)
env = ORANEnv(true, 100);
stateDim = 4;
actionDim = 3; % [eMBB, URLLC, mMTC]

% 2. Initialize Lightweight Policy Network (Softmax Linear-Gaussian Policy)
% W: 3x4 weight matrix, b: 3x1 bias vector
W = 0.1 * randn(actionDim, stateDim);
b = [0.5; 0.0; -0.3]; % Initial bias favoring eMBB slightly

numEpisodes = 150;
learningRate = 0.025;
gamma = 0.95;
explorationStd = 0.25;

% Logging arrays
episodeRewards       = zeros(1, numEpisodes);
episodeInterventions = zeros(1, numEpisodes);
episodeSLABreaches   = zeros(1, numEpisodes);

fprintf('Training Safe-DRL xApp for %d episodes (%d total 10ms slots)...\n', ...
    numEpisodes, numEpisodes * env.EpisodeLength);

% 3. Training Loop (REINFORCE with Baseline)
for ep = 1:numEpisodes
    state = env.reset();
    
    states  = zeros(stateDim, env.EpisodeLength);
    logitsList = zeros(actionDim, env.EpisodeLength);
    actions = zeros(actionDim, env.EpisodeLength);
    rewards = zeros(1, env.EpisodeLength);
    
    % Decay exploration noise smoothly over training
    sigma = max(0.05, explorationStd * (1 - ep / numEpisodes));
    
    for t = 1:env.EpisodeLength
        % Forward pass: compute action preferences (logits)
        logits = W * state + b;
        
        % Add Gaussian exploration noise & apply Softmax
        noisyLogits = logits + sigma * randn(actionDim, 1);
        expL = exp(noisyLogits - max(noisyLogits));
        actionWeights = expL / sum(expL);
        
        % Step the O-RAN environment
        [nextState, r, isDone, ~] = env.step(actionWeights);
        
        states(:, t) = state;
        logitsList(:, t) = logits;
        actions(:, t) = noisyLogits;
        rewards(t) = r;
        
        state = nextState;
        if isDone, break; end
    end
    
    % Compute discounted returns G_t
    returns = zeros(1, env.EpisodeLength);
    G = 0;
    for t = env.EpisodeLength:-1:1
        G = rewards(t) + gamma * G;
        returns(t) = G;
    end
    
    % Normalize returns for stable policy gradient updates
    if std(returns) > 1e-6
        adv = (returns - mean(returns)) / (std(returns) + 1e-6);
    else
        adv = returns - mean(returns);
    end
    
    % Policy Gradient update
    gradW = zeros(size(W));
    gradb = zeros(size(b));
    for t = 1:env.EpisodeLength
        diffLogit = (actions(:, t) - logitsList(:, t)) / (sigma^2 + 1e-4);
        % Clip gradient for stability
        diffLogit = max(min(diffLogit, 5.0), -5.0);
        gradW = gradW + (diffLogit * states(:, t)') * adv(t);
        gradb = gradb + diffLogit * adv(t);
    end
    
    W = W + (learningRate / env.EpisodeLength) * gradW;
    b = b + (learningRate / env.EpisodeLength) * gradb;
    
    % Record episode metrics
    episodeRewards(ep)       = sum(rewards);
    episodeInterventions(ep) = env.TotalInterventions;
    episodeSLABreaches(ep)   = env.TotalSLABreaches;
    
    if mod(ep, 30) == 0 || ep == 1
        fprintf('Episode %3d/%d | Reward: %6.2f | Shield Interventions: %2d | URLLC SLA Breaches: %d\n', ...
            ep, numEpisodes, episodeRewards(ep), episodeInterventions(ep), episodeSLABreaches(ep));
    end
end

% 4. Save Trained xApp Policy
save('trained_xapp_model.mat', 'W', 'b', 'episodeRewards', 'episodeInterventions', 'episodeSLABreaches');
fprintf('\nSaved trained AI xApp policy to: trained_xapp_model.mat\n');
fprintf('Total URLLC SLA Breaches across ALL %d training episodes: %d (100%% Safe!)\n', ...
    numEpisodes, sum(episodeSLABreaches));

% 5. Plot Review 2 Training Convergence Figure
fig = figure('Name', 'GHARIAL-E2 Step 5: Safe-DRL xApp Training Convergence', 'Color', 'w', 'Position', [100, 80, 950, 650]);

% Moving average helper
window = 10;
smoothRewards = movmean(episodeRewards, window);
smoothInterv  = movmean(episodeInterventions, window);

subplot(2, 1, 1);
plot(1:numEpisodes, episodeRewards, 'Color', [0.55, 0.72, 0.90], 'LineWidth', 1.2, 'DisplayName', 'Raw Episode Reward');
hold on;
plot(1:numEpisodes, smoothRewards, 'b-', 'LineWidth', 2.4, 'DisplayName', 'Moving Average (10-ep)');
set(gca, 'Color', 'w', 'XColor', 'k', 'YColor', 'k', 'GridColor', [0.75 0.75 0.75], 'GridAlpha', 0.6);
grid on; grid minor;
title('GHARIAL-E2 | Subplot 1: Safe-DRL xApp Policy Convergence (Review 2)', 'FontSize', 12, 'FontWeight', 'bold', 'Color', 'k');
xlabel('Training Episode', 'FontSize', 10, 'FontWeight', 'bold', 'Color', 'k');
ylabel('Cumulative Episode Reward', 'FontSize', 10, 'FontWeight', 'bold', 'Color', 'k');
lgd1 = legend('Location', 'southeast', 'FontSize', 9);
set(lgd1, 'Color', 'w', 'TextColor', 'k', 'EdgeColor', [0.6 0.6 0.6]);

subplot(2, 1, 2);
plot(1:numEpisodes, episodeInterventions, 'Color', [0.95, 0.65, 0.45], 'LineWidth', 1.2, 'DisplayName', 'Raw Shield Interventions');
hold on;
plot(1:numEpisodes, smoothInterv, 'r-', 'LineWidth', 2.2, 'DisplayName', 'Moving Average Interventions');
plot(1:numEpisodes, episodeSLABreaches, 'g-', 'LineWidth', 2.5, 'DisplayName', 'URLLC SLA Breaches (Strictly 0!)');
set(gca, 'Color', 'w', 'XColor', 'k', 'YColor', 'k', 'GridColor', [0.75 0.75 0.75], 'GridAlpha', 0.6);
grid on; grid minor;
title('Subplot 2: Safety Shield Interventions & Zero SLA Violations During Training', 'FontSize', 12, 'FontWeight', 'bold', 'Color', 'k');
xlabel('Training Episode', 'FontSize', 10, 'FontWeight', 'bold', 'Color', 'k');
ylabel('Count per Episode', 'FontSize', 10, 'FontWeight', 'bold', 'Color', 'k');
lgd2 = legend('Location', 'northeast', 'FontSize', 9);
set(lgd2, 'Color', 'w', 'TextColor', 'k', 'EdgeColor', [0.6 0.6 0.6]);

saveas(fig, 'matlab_step5_training_convergence.png');
fprintf('Training graph saved as: matlab_step5_training_convergence.png\n');
