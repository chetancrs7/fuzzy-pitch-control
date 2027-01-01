function runGainCalculation()
%RUNGAINCALCULATION Derive PID gains from the behaviour of the turbine.
%   Part 1 measures how strongly pitch acts at each wind speed. Part 2
%   calculates gains for different design wind speeds and looks for the one
%   whose gains suit the whole range best. Part 3 shows what each part of the
%   controller contributes to the damping.
%
%   The targets are those of NREL's pitch controller (NREL/TP-500-38060,
%   pp. 22 to 25): a natural frequency of 0.6 rad/s and a damping ratio of 0.7.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

naturalFrequency = 0.6;                     % rad/s
targetDamping = 0.7;
recoveryRate = 0.1 * naturalFrequency;      % 1/s, the integral acts slowly

turbine = getTurbineParameters();
actuator = getPitchActuatorParameters();
linear = linearizeTurbine(turbine, 12:25);

fprintf("\nReaction of the rotor close to its balance\n");
fprintf("  %-10s %12s %22s %28s\n", "Wind", "Pitch angle", "Time constant alone", "Effect of 1 deg of pitch");
for index = find(ismember(linear.windSpeed, [12 14 16 18 20 22 25]))
    fprintf("  %2d m/s %12.2f deg %18.1f s %20.3f rpm/s\n", linear.windSpeed(index), ...
        rad2deg(linear.pitchAngle(index)), 1 / linear.selfCorrection(index), ...
        linear.pitchEffect(index) * deg2rad(1) * 60 / (2 * pi));
end

fprintf("\nGains for different design wind speeds\n");
fprintf("  %-10s %8s %8s %8s %30s\n", "Design at", "Kp", "Ki", "Kd", "Lowest damping, 12 to 25 m/s");
for windSpeed = 13:18
    gains = calculatePidGains(linearizeTurbine(turbine, windSpeed), ...
        naturalFrequency, targetDamping, recoveryRate);
    [lowest, position] = min(calculateLoopDamping(linear, useGains(gains), actuator));
    fprintf("  %2d m/s    %8.1f %8.2f %8.1f %16.2f at %d m/s\n", windSpeed, gains.proportional, ...
        gains.integral, gains.derivative, lowest, linear.windSpeed(position));
end

initialGains = struct("proportional", 20, "integral", 1, "derivative", 32);
variants = {"P only", struct("proportional", 20, "integral", 0, "derivative", 0); ...
    "P and I, no D", struct("proportional", 20, "integral", 1, "derivative", 0); ...
    "Initial gains", initialGains; ...
    "Tuned gains", pidConfig().gains};
damping = zeros(size(variants, 1), numel(linear.windSpeed));

fprintf("\nDamping ratio (1: no swinging, 0: swings forever, below 0: unstable)\n");
fprintf("  %-16s%s\n", "Wind (m/s)", sprintf("%7d", linear.windSpeed(1:2:end)));
for row = 1:size(variants, 1)
    damping(row, :) = calculateLoopDamping(linear, useGains(variants{row, 2}), actuator);
    fprintf("  %-16s%s\n", variants{row, 1}, sprintf("%7.2f", damping(row, 1:2:end)));
end

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 760 420]);
axesHandle = axes(figureHandle);
applyPlotStyle(axesHandle);
shown = [1 3 4];
plot(axesHandle, linear.windSpeed, damping(shown, :), "-o", "LineWidth", 1.75);
ylim(axesHandle, [0 1]);
xlim(axesHandle, [12 25]);
title(axesHandle, "Damping of the closed loop with different PID gains", "FontSize", 12);
xlabel(axesHandle, "Wind speed (m/s)");
ylabel(axesHandle, "Damping ratio of the slowest-fading swing");
legend(axesHandle, string(variants(shown, 1)), "Location", "northwest", "Box", "off");
figurePath = saveExperimentOutput("pid_tuning_damping", figureHandle, ...
    struct("linear", linear, "variants", {variants}, "damping", damping));
fprintf("  Figure: %s\n", figurePath);
end

function config = useGains(gains)
%USEGAINS PID configuration with other gains.
config = pidConfig();
config.gains = gains;
end
