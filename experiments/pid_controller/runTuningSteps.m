function runTuningSteps()
%RUNTUNINGSTEPS Simulate the gains that led to the tuned PID controller.
%   Part 1 uses the proportional part alone, with a low, a medium and a high
%   gain. Part 2 compares complete sets of gains for sudden wind changes of
%   1 m/s at the lower end, in the middle and at the upper end of the wind
%   range. Part 3 varies only the integral gain while the wind rises steadily.
%
%   These cases differ from the scenarios in simulationConfig on purpose. The
%   scenarios can then show whether the gains also work in cases that were not
%   used to find them.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

compareProportionalGains();
compareGains();
compareIntegralGains();
end

function compareProportionalGains()
%COMPAREPROPORTIONALGAINS The proportional part alone at 18 m/s.
wind = createWindProfile("step", [17.5 18.5], StartTime=5);
linear = linearizeTurbine(getTurbineParameters(), 18);
fprintf("\nProportional part alone, wind step from 17.5 to 18.5 m/s at 5 s\n");
fprintf("  %-6s %9s %9s %14s %9s %13s\n", "Kp", "Highest", "Lowest", "Within 1 %", "Damping", "Blade travel");
for proportionalGain = [2 20 100]
    config = pidConfig();
    config.gains = struct("proportional", proportionalGain, "integral", 0, "derivative", 0);
    results = simulateWith(config.gains, wind, 90);
    deviation = (results.rotorSpeed ./ results.referenceRotorSpeed - 1) * 100;
    fprintf("  %-6g %7.2f %% %7.2f %% %14s %9.2f %9.2f deg\n", proportionalGain, max(deviation), ...
        min(deviation), describeSettling(results, 5), ...
        calculateLoopDamping(linear, config, getPitchActuatorParameters()), ...
        sum(abs(diff(results.pitchAngleDeg))));
end
end

function compareGains()
%COMPAREGAINS Sudden wind changes with four sets of gains.
variants = {"P only", struct("proportional", 20, "integral", 0, "derivative", 0); ...
    "Initial gains", struct("proportional", 20, "integral", 1, "derivative", 32); ...
    "Design at 13 m/s", struct("proportional", 44, "integral", 2.3, "derivative", 89); ...
    "Tuned gains", pidConfig().gains};
changes = [12.5 13.5; 13.5 12.5; 17.5 18.5; 18.5 17.5; 24 25; 25 24]; % m/s

fprintf("\nSudden wind change of 1 m/s at 5 s\n");
fprintf("  %-18s %-14s %9s %9s %12s %14s\n", "Gains", "Wind (m/s)", "Highest", "Lowest", ...
    "Within 1 %", "Blade travel");
speeds = struct();
for row = 1:size(variants, 1)
    for change = 1:size(changes, 1)
        wind = createWindProfile("step", changes(change, :), StartTime=5);
        results = simulateWith(variants{row, 2}, wind, 45);
        speeds(row, change).time = results.time;
        speeds(row, change).rotorSpeedRpm = results.rotorSpeedRpm;
        deviation = (results.rotorSpeed ./ results.referenceRotorSpeed - 1) * 100;
        fprintf("  %-18s %4.1f -> %4.1f  %7.2f %% %7.2f %% %12s %9.2f deg\n", variants{row, 1}, ...
            changes(change, :), max(deviation), min(deviation), ...
            describeSettling(results, 5), sum(abs(diff(results.pitchAngleDeg))));
    end
end

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 1000 420]);
layout = tiledlayout(figureHandle, 1, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, "Rotor speed after a sudden wind increase of 1 m/s", "FontSize", 12, "FontWeight", "bold");
shown = [1 2 4];
for change = [1 5]
    axesHandle = nexttile(layout);
    applyPlotStyle(axesHandle);
    for row = shown
        plot(axesHandle, speeds(row, change).time, speeds(row, change).rotorSpeedRpm, "LineWidth", 1.75);
    end
    yline(axesHandle, 12.1, "--", "Color", [0.4 0.4 0.4], "LineWidth", 1.25);
    ylim(axesHandle, [11.5 12.9]);
    xlim(axesHandle, [0 45]);
    title(axesHandle, compose("From %g to %g m/s", changes(change, :)), ...
        "FontSize", 10, "FontWeight", "normal");
    xlabel(axesHandle, "Time (s)");
    ylabel(axesHandle, "Rotor speed (rpm)");
    legend(axesHandle, [string(variants(shown, 1)); "Reference"], "Location", "northeast", "Box", "off");
end
figurePath = saveExperimentOutput("pid_tuning_steps", figureHandle, ...
    struct("variants", {variants}, "changes", changes, "speeds", speeds));
fprintf("  Figure: %s\n", figurePath);
end

function text = describeSettling(results, changeTime)
%DESCRIBESETTLING Time from the wind change until the rotor stays within 1 %.
settlingTime = findSettlingTime(results) - changeTime;
if isnan(settlingTime)
    text = "still outside";
else
    text = compose("%.1f s", max(0, settlingTime));
end
end

function compareIntegralGains()
%COMPAREINTEGRALGAINS What the integral does while the wind keeps rising.
wind = createWindProfile("ramp", [14 18], StartTime=5, RampDuration=40);
fprintf("\nWind rises from 14 to 18 m/s between 5 and 45 s, only Ki changes\n");
fprintf("  %-8s %24s %20s %24s\n", "Ki", "Average error, 25 to 45 s", "Lowest afterwards", "Lowest damping");
turbine = getTurbineParameters();
linear = linearizeTurbine(turbine, 12:25);
for integralGain = [0 0.9 1.8 3.6 7.2]
    gains = pidConfig().gains;
    gains.integral = integralGain;
    results = simulateWith(gains, wind, 90);
    speedErrorRpm = results.speedError * 60 / (2 * pi);
    config = pidConfig();
    config.gains = gains;
    fprintf("  %-8.1f %+20.4f rpm %+16.4f rpm %20.2f\n", integralGain, ...
        mean(speedErrorRpm(results.time >= 25 & results.time < 45)), ...
        min(speedErrorRpm(results.time >= 45)), ...
        min(calculateLoopDamping(linear, config, getPitchActuatorParameters())));
end
end

function results = simulateWith(gains, wind, duration)
%SIMULATEWITH Closed loop with a PID controller that uses other gains.
config = pidConfig();
config.gains = gains;
results = simulateClosedLoop(getTurbineParameters(), getPitchActuatorParameters(), ...
    createPidController(config), wind, duration);
end
