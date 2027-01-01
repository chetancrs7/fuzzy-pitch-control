function figureHandle = plotBiasSensitivity(trials, settings)
%PLOTBIASSENSITIVITY What a sensor that is constantly wrong does to the rotor.
%   FIGUREHANDLE = PLOTBIASSENSITIVITY(TRIALS, SETTINGS) uses the cases of the
%   experiment sensor_bias. It shows the mean speed error, the root mean square error
%   and the blade travel against the error of the sensor. The dashed line is the speed
%   error of a controller that trusts its sensor completely. The lines have a gap at
%   zero, because a correct sensor is not part of this experiment.
%
%   Inputs:
%     trials   - Tables from runComparison below each other.
%     settings - Structure from comparisonConfig.

arguments
    trials table
    settings (1,1) struct
end

cases = settings.cases([settings.cases.experiment] == "sensor_bias");
ratedSpeed = getTurbineParameters().ratedRotorSpeed;
bias = arrayfun(@(item) 100 * item.scenario.sensor.bias.value / ratedSpeed, cases);

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 50 1200 420]);
layout = tiledlayout(figureHandle, 1, 3, "TileSpacing", "compact", "Padding", "compact");
title(layout, "A sensor that is constantly wrong, 18 m/s", "FontSize", 12, "FontWeight", "bold");
xlabel(layout, "Error of the sensor (% of rated speed)", "FontSize", 10);

positions = [bias(bias < 0), 0, bias(bias > 0)];
markers = ["o", "s", "^", "d"]; % several curves lie on top of each other
for name = ["MeanSpeedError", "SpeedRmse", "PitchTravelRate"]
    measure = settings.measures(settings.measures.Name == name, :);
    axesHandle = nexttile(layout);
    applyPlotStyle(axesHandle);
    if name == "MeanSpeedError"
        plot(axesHandle, bias, -bias, "--", "Color", [0.35 0.35 0.35], "HandleVisibility", "off");
    end
    for index = 1:numel(settings.configurations)
        configuration = settings.configurations(index);
        values = NaN(size(bias));
        for column = 1:numel(cases)
            values(column) = trials.(name)(trials.Case == cases(column).name & ...
                trials.Configuration == configuration.name);
        end
        values = [values(bias < 0), NaN, values(bias > 0)];
        plot(axesHandle, positions, values, "-" + markers(index), "LineWidth", 1.5, ...
            "MarkerSize", 12 - 2 * index, "Color", getConfigurationColour(configuration));
    end
    xlim(axesHandle, 1.15 * [min(bias), max(bias)]);
    title(axesHandle, measure.Label, "FontSize", 10, "FontWeight", "normal");
    ylabel(axesHandle, measure.Unit);
    if name ~= "MeanSpeedError"
        ylim(axesHandle, [0 max(1, 1.1 * max(trials.(name)(ismember(trials.Case, [cases.name]))))]);
    end
end
legendHandle = legend(axesHandle, [settings.configurations.label], ...
    "Orientation", "horizontal", "Box", "off");
legendHandle.Layout.Tile = "north";
end
