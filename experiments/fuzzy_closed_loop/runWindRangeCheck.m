function runWindRangeCheck()
%RUNWINDRANGECHECK Sudden wind changes across the whole above-rated range.
%   The wind changes by 2 m/s, up and down, at six wind speeds. This tests the
%   assumption A-21, that the rules suit every above-rated wind speed.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

turbine = getTurbineParameters();
actuator = getPitchActuatorParameters();
controller = createFuzzyController();

stepTime = 2;                       % s
lowerSpeeds = [12 14 16 18 20 23];  % m/s
highest = zeros(2, numel(lowerSpeeds));
lowest = zeros(2, numel(lowerSpeeds));

fprintf("\nSudden change of 2 m/s, deviation from rated speed\n");
fprintf("  %-14s %9s %9s %12s %12s\n", "Wind (m/s)", "Highest", "Lowest", "Within 1 %", "End (rpm)");
for column = 1:numel(lowerSpeeds)
    increase = lowerSpeeds(column) + [0 2];
    changes = [increase; flip(increase)];
    for direction = 1:2
        wind = createWindProfile("step", changes(direction, :), StartTime=stepTime);
        results = simulateClosedLoop(turbine, actuator, controller, wind, 30);
        deviation = (results.rotorSpeed ./ results.referenceRotorSpeed - 1) * 100;
        highest(direction, column) = max(deviation);
        lowest(direction, column) = min(deviation);
        fprintf("  %2d -> %2d       %7.2f %% %7.2f %% %10.1f s %12.4f\n", changes(direction, :), ...
            max(deviation), min(deviation), findSettlingTime(results) - stepTime, ...
            results.rotorSpeedRpm(end));
    end
end

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 820 420]);
layout = tiledlayout(figureHandle, 1, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, "Rotor speed after a sudden wind change of 2 m/s", ...
    "FontSize", 12, "FontWeight", "bold");
panelTitles = ["Wind increases by 2 m/s", "Wind decreases by 2 m/s"];
for direction = 1:2
    axesHandle = nexttile(layout);
    applyPlotStyle(axesHandle);
    plot(axesHandle, lowerSpeeds, highest(direction, :), "-o", "LineWidth", 1.75);
    plot(axesHandle, lowerSpeeds, lowest(direction, :), "-o", "LineWidth", 1.75);
    yline(axesHandle, 0, "Color", [0.4 0.4 0.4]);
    ylim(axesHandle, [-6 6]);
    title(axesHandle, panelTitles(direction), "FontSize", 10, "FontWeight", "normal");
    xlabel(axesHandle, "Lower wind speed of the step (m/s)");
    ylabel(axesHandle, "Deviation from rated speed (%)");
    legend(axesHandle, ["Highest speed", "Lowest speed"], "Location", "northeast", "Box", "off");
end
figurePath = saveExperimentOutput("closed_loop_wind_range_fuzzy", figureHandle, ...
    struct("lowerSpeeds", lowerSpeeds, "highest", highest, "lowest", lowest));
fprintf("  Figure: %s\n", figurePath);
end
