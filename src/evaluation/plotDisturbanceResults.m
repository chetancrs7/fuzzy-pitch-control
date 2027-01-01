function figureHandle = plotDisturbanceResults(results, figureTitle, options)
%PLOTDISTURBANCERESULTS Plot a simulation with turbulence or sensor errors.
%   FIGUREHANDLE = PLOTDISTURBANCERESULTS(RESULTS, FIGURETITLE) draws the signals
%   of simulateClosedLoop that explain the effect of the disturbances:
%     - wind speed and turbulence, when the wind is turbulent
%     - measured, filtered and actual rotor speed and the measurement error, when
%       the measurement is not exact
%     - always: actual rotor speed, pitch angle, pitch-rate command and power
%
%   The axes are the same for both controllers, unless a signal would be cut off.
%   In every panel, "actual" is the true state of the turbine, and "measured" is
%   what the sensor reports.
%
%   Optional name-value input:
%     TimeRange - Start and end of the section to draw (s). Default: everything.
%                 A few seconds show single measurements.

arguments
    results (1,1) struct
    figureTitle (1,1) string
    options.TimeRange (1,2) double {mustBeReal} = [0 Inf]
end

isShown = results.time >= options.TimeRange(1) & results.time <= options.TimeRange(2);
if nnz(isShown) < 2
    error("fuzzyPitch:plotDisturbanceResults:emptyRange", ...
        "The simulation has no data between %g and %g s.", options.TimeRange(1), options.TimeRange(2));
end
time = results.time(isShown);
pick = @(name) results.(name)(isShown);

isTurbulent = any(results.turbulenceIntensity > 0);
isMeasurementExact = all(results.measurementError == 0);
rowCount = 2 + isTurbulent + ~isMeasurementExact;

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 50 1000 250 * rowCount]);
layout = tiledlayout(figureHandle, rowCount, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, figureTitle, "FontSize", 12, "FontWeight", "bold");
xlabel(layout, "Time (s)", "FontSize", 10);

toRpm = 60 / (2 * pi);
grey = [0.4 0.4 0.4];
referenceStyle = {"--", "Color", grey, "LineWidth", 1.25};

drawPanel = @(varargin) drawSignalPanel(layout, time, varargin{:});

if isTurbulent
    axesHandle = drawPanel(pick("windSpeed"), "Wind speed at the rotor", "Wind speed (m/s)", [13 24]);
    plot(axesHandle, time, pick("meanWindSpeed"), referenceStyle{:});
    showLegend(axesHandle, ["Wind speed", "Mean"]);

    axesHandle = drawPanel(pick("turbulence"), "Turbulence component", "Difference to mean (m/s)", [-5 5]);
    yline(axesHandle, 0, "Color", grey);
end

if ~isMeasurementExact
    drawMeasuredSpeed(layout, results, isShown);

    axesHandle = drawPanel(pick("measurementError") * toRpm, ...
        "Error of the speed that the controller receives", "Error (rpm)", [-1 1]);
    yline(axesHandle, 0, "Color", grey);
end

axesHandle = drawPanel(pick("rotorSpeedRpm"), "Actual rotor speed", "Rotor speed (rpm)", [11.2 13]);
plot(axesHandle, time, pick("referenceRotorSpeedRpm"), referenceStyle{:});
showLegend(axesHandle, ["Actual", "Reference"]);

drawPanel(pick("pitchAngleDeg"), "Blade pitch angle", "Pitch angle (°)", [8 21]);

axesHandle = drawPanel([pick("pitchRateCommandDeg"), pick("pitchRateDeg")], ...
    "Pitch-rate command and movement", "Pitch rate (°/s)", [-9 12]);
showLegend(axesHandle, ["Command", "Actual blades"]);

axesHandle = drawPanel([pick("aerodynamicPower"), pick("electricalPower")] * 1e-6, ...
    "Power", "Power (MW)", [3 8]);
showLegend(axesHandle, ["Captured from the wind", "Generated electricity"]);
end

function showLegend(axesHandle, names)
%SHOWLEGEND Legend in one line above the curves, readable on dense noise.
highest = max(arrayfun(@(curve) max(curve.YData), findobj(axesHandle, "Type", "line")));
limits = ylim(axesHandle);
ylim(axesHandle, [limits(1), max(limits(2), highest + 0.18 * diff(limits))]);
legend(axesHandle, names, "Location", "north", "Orientation", "horizontal", ...
    "Color", "white", "EdgeColor", "none");
end

function drawMeasuredSpeed(layout, results, isShown)
%DRAWMEASUREDSPEED What the sensor reports, next to the truth.
%   The actual speed is drawn last, so that the noise cannot hide it.
names = ["measuredRotorSpeedRpm", "filteredRotorSpeedRpm", "rotorSpeedRpm", "referenceRotorSpeedRpm"];
labels = ["Measured", "Filtered", "Actual", "Reference"];
if ~any(results.isFilterActive)
    names(2) = [];
    labels(2) = [];
end
signals = zeros(nnz(isShown), numel(names));
for column = 1:numel(names)
    signals(:, column) = results.(names(column))(isShown);
end

axesHandle = drawSignalPanel(layout, results.time(isShown), signals, ...
    "Rotor speed: measured and actual", "Rotor speed (rpm)", [10.9 13.8]);
lines = flip(findobj(axesHandle, "Type", "line"));
colours = axesHandle.ColorOrder;
if any(results.sensorNoise ~= 0)
    set(lines(1), "Color", [0.72 0.72 0.72], "LineWidth", 0.75);
else
    set(lines(1), "Color", colours(3, :), "LineWidth", 1.25);
end
set(lines(end - 1), "Color", colours(1, :), "LineWidth", 1.75);
set(lines(end), "Color", [0.4 0.4 0.4], "LineStyle", "--");
if numel(lines) == 4
    set(lines(2), "Color", colours(2, :));
end
showLegend(axesHandle, labels);
end
