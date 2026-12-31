function results = runPitchVariationExperiment()
%RUNPITCHVARIATIONEXPERIMENT Experiment D: effect of the blade pitch angle.
%   The rotor speed is held at its rated value, so the curves show only the
%   aerodynamics and not a simulation over time.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

turbine = getTurbineParameters();
windSpeeds = [12 16 20];                     % m/s
pitchAngleDeg = (0:0.1:25).';                % deg
quantities = ["powerCoefficient", "power", "torque"];
scales = [1 1e-6 1e-6];
labels = ["Power coefficient (-)", "Aerodynamic power (MW)", "Aerodynamic torque (MN·m)"];

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 760 860]);
layout = tiledlayout(figureHandle, 3, 1, "TileSpacing", "compact", "Padding", "compact");
title(layout, "D: effect of blade pitch at rated rotor speed (12.1 rpm)", ...
    "FontSize", 12, "FontWeight", "bold");
for panel = 3:-1:1
    axesHandles(panel) = nexttile(layout, panel);
    applyPlotStyle(axesHandles(panel));
    ylabel(axesHandles(panel), labels(panel));
end
xlabel(axesHandles(3), "Blade pitch angle (°)");

fprintf("\nExperiment D: pitch variation at rated rotor speed\n");
for index = numel(windSpeeds):-1:1
    windSpeed = windSpeeds(index);
    curve = calculateAerodynamics(turbine, windSpeed, turbine.ratedRotorSpeed, ...
        deg2rad(pitchAngleDeg));
    steadyPitch = findSteadyPitchAngle(turbine, windSpeed);
    steadyPoint = calculateAerodynamics(turbine, windSpeed, turbine.ratedRotorSpeed, steadyPitch);

    results(index).windSpeed = windSpeed;
    results(index).pitchAngleDeg = pitchAngleDeg;
    results(index).aerodynamics = curve;
    results(index).steadyPitchAngleDeg = rad2deg(steadyPitch);

    for panel = 1:3
        name = quantities(panel);
        colour = axesHandles(panel).ColorOrder(index, :);
        lines(panel, index) = plot(axesHandles(panel), pitchAngleDeg, ...
            curve.(name) * scales(panel), "LineWidth", 1.75, "Color", colour);
        plot(axesHandles(panel), rad2deg(steadyPitch), steadyPoint.(name) * scales(panel), "o", ...
            "MarkerSize", 8, "MarkerFaceColor", colour, "MarkerEdgeColor", "white");
    end
end
for index = 1:numel(windSpeeds)
    curve = results(index).aerodynamics;
    [maxPower, maxIndex] = max(curve.power);
    fprintf("  %d m/s: power %.2f MW at 0 deg, highest %.2f MW at %.1f deg, " + ...
        "rated at %.2f deg, %.2f MW at 25 deg\n", windSpeeds(index), curve.power(1) * 1e-6, ...
        maxPower * 1e-6, pitchAngleDeg(maxIndex), results(index).steadyPitchAngleDeg, ...
        curve.power(end) * 1e-6);
end
for panel = 1:3
    yline(axesHandles(panel), 0, "Color", [0.4 0.4 0.4]);
end
legendHandle = legend(axesHandles(1), lines(1, :), ...
    compose("%d m/s (dot: steady operating point)", windSpeeds), ...
    "Orientation", "horizontal", "Box", "off");
legendHandle.Layout.Tile = "south";

figurePath = saveExperimentOutput("turbine_pitch_variation", figureHandle, struct("results", results));
fprintf("  Figure: %s\n", figurePath);
end
