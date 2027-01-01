function runAntiWindupCheck()
%RUNANTIWINDUPCHECK What happens while the blades cannot follow the controller.
%   Large sudden wind drops push the command to its limit. The first case
%   saturates the pitch rate. In the second one, the blades also wait at 0
%   degrees, which the controller cannot see. Each case runs with both
%   protections, with one of them and without any. Before that, fast wind ramps
%   show how large the integral has to be for its normal work.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

measureNeededIntegral();

variants = struct("name", {"Both protections", "Only anti-windup", "Only integral limit", "None"}, ...
    "hasAntiWindup", {true, true, false, false}, ...
    "integralLimitDeg", {pidConfig().integralLimitDeg, Inf, pidConfig().integralLimitDeg, Inf});
changes = [25 14; 25 12]; % m/s

fprintf("\nProtection against windup after a sudden wind drop at 5 s\n");
fprintf("  %-12s %-20s %10s %22s %12s %22s\n", "Wind (m/s)", "Protection", "Lowest", ...
    "Highest after the drop", "Within 1 %", "Integral reaches");
runs = cell(size(changes, 1), numel(variants));
for change = 1:size(changes, 1)
    wind = createWindProfile("step", changes(change, :), StartTime=5);
    for column = 1:numel(variants)
        config = pidConfig();
        config.hasAntiWindup = variants(column).hasAntiWindup;
        config.integralLimitDeg = variants(column).integralLimitDeg;
        results = simulateClosedLoop(getTurbineParameters(), getPitchActuatorParameters(), ...
            createPidController(config), wind, 90);
        runs{change, column} = results;
        fprintf("  %2d -> %-6d %-20s %6.3f rpm %18.3f rpm %10.1f s %16.2f deg/s\n", ...
            changes(change, :), variants(column).name, min(results.rotorSpeedRpm), ...
            max(results.rotorSpeedRpm), findSettlingTime(results) - 5, ...
            min(results.controller.integralDeg));
    end
end
timeStep = simulationConfig().timeStep;
for change = 1:size(changes, 1)
    protected = runs{change, 1};
    fprintf("  %d -> %d: output limited for %.2f s, blades at 0 degrees for %.1f s\n", ...
        changes(change, :), nnz(protected.controller.isOutputLimited) * timeStep, ...
        nnz(protected.isAngleLimited) * timeStep);
end

figurePath = saveExperimentOutput("pid_anti_windup", drawComparison(runs{1, 1}, runs{1, 4}), ...
    struct("variants", variants, "changes", changes, "runs", {runs}));
fprintf("  Figure: %s\n", figurePath);
end

function measureNeededIntegral()
%MEASURENEEDEDINTEGRAL Largest integral while the wind changes steadily.
%   The limit of the integral must be higher than these values.
config = pidConfig();
config.integralLimitDeg = Inf;
fprintf("\nIntegral contribution in fast wind ramps, without its limit of %g deg/s\n", ...
    pidConfig().integralLimitDeg);
for ramp = [13 25 10; 25 13 10; 12 20 5].'
    wind = createWindProfile("ramp", ramp(1:2).', StartTime=5, RampDuration=ramp(3));
    results = simulateClosedLoop(getTurbineParameters(), getPitchActuatorParameters(), ...
        createPidController(config), wind, 60);
    fprintf("  %2d -> %2d m/s in %2d s: %.2f deg/s\n", ramp, max(abs(results.controller.integralDeg)));
end
end

function figureHandle = drawComparison(protected, unprotected)
%DRAWCOMPARISON Show the same wind drop with and without protection.
figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 1000 620]);
layout = tiledlayout(figureHandle, 2, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, "Sudden wind decrease from 25 to 14 m/s, with and without protection against windup", ...
    "FontSize", 12, "FontWeight", "bold");

axesHandle = drawPanel(layout, "Rotor speed", "Rotor speed (rpm)");
plot(axesHandle, protected.time, protected.rotorSpeedRpm, "LineWidth", 1.75);
plot(axesHandle, unprotected.time, unprotected.rotorSpeedRpm, "LineWidth", 1.75);
yline(axesHandle, protected.referenceRotorSpeedRpm(1), "--", "Color", [0.4 0.4 0.4], "LineWidth", 1.25);
legend(axesHandle, ["With protection", "Without", "Reference"], "Location", "southeast", "Box", "off");

axesHandle = drawPanel(layout, "Integral contribution", "Pitch rate (°/s)");
plot(axesHandle, protected.time, protected.controller.integralDeg, "LineWidth", 1.75);
plot(axesHandle, unprotected.time, unprotected.controller.integralDeg, "LineWidth", 1.75);
legend(axesHandle, ["With protection", "Without"], "Location", "southeast", "Box", "off");

axesHandle = drawPanel(layout, "Output of the protected controller", "Pitch rate (°/s)");
plot(axesHandle, protected.time, protected.controller.unlimitedCommandDeg, "LineWidth", 3, ...
    "Color", [0.75 0.75 0.75]);
plot(axesHandle, protected.time, protected.controller.pitchRateCommandDeg, "LineWidth", 1.5, ...
    "Color", axesHandle.ColorOrder(1, :));
limit = pidConfig().outputLimitDeg;
yline(axesHandle, [-limit, limit], "--", "Color", [0.4 0.4 0.4], "LineWidth", 1.25);
legend(axesHandle, ["Before the limit", "After the limit", "Limit"], "Location", "southeast", "Box", "off");
xlabel(axesHandle, "Time (s)");

axesHandle = drawPanel(layout, "Blade pitch angle", "Pitch angle (°)");
plot(axesHandle, protected.time, protected.pitchAngleDeg, "LineWidth", 1.75);
plot(axesHandle, unprotected.time, unprotected.pitchAngleDeg, "LineWidth", 1.75);
legend(axesHandle, ["With protection", "Without"], "Location", "northeast", "Box", "off");
xlabel(axesHandle, "Time (s)");
end

function axesHandle = drawPanel(layout, panelTitle, label)
%DRAWPANEL Create one empty panel.
axesHandle = nexttile(layout);
applyPlotStyle(axesHandle);
title(axesHandle, panelTitle, "FontSize", 10, "FontWeight", "normal");
ylabel(axesHandle, label);
xlim(axesHandle, [0 40]);
end
