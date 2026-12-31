function comparison = runOperatingPointComparison()
%RUNOPERATINGPOINTCOMPARISON Compare steady pitch angles with the NREL report.
%   The published values are in data/raw/nrel5mw/steady_state_pitch.csv.
%   The result is also written to results/tables.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
turbine = getTurbineParameters();
published = readtable(fullfile(projectRoot, "data", "raw", "nrel5mw", "steady_state_pitch.csv"));

% At exactly rated wind speed the model stays just below rated power, so no
% pitch angle balances it. That case is reported separately.
powerAtRatedWind = calculateAerodynamics(turbine, turbine.ratedWindSpeed, ...
    turbine.ratedRotorSpeed, 0).power;
excessPower = @(v) calculateAerodynamics(turbine, v, turbine.ratedRotorSpeed, 0).power ...
    - turbine.ratedMechanicalPower;
modelRatedWindSpeed = fzero(excessPower, [11 12]);
published = published(published.windSpeed > turbine.ratedWindSpeed, :);

WindSpeed = published.windSpeed;
PublishedPitchDeg = published.pitchAngleDeg;
steadyPitch = arrayfun(@(v) findSteadyPitchAngle(turbine, v), WindSpeed);
ModelPitchDeg = rad2deg(steadyPitch);
DifferenceDeg = ModelPitchDeg - PublishedPitchDeg;

% Change of power with pitch, by central difference, in MW per degree.
step = deg2rad(0.05);
powerAt = @(angle) calculateAerodynamics(turbine, WindSpeed, ...
    repmat(turbine.ratedRotorSpeed, size(WindSpeed)), angle).power;
ModelSensitivity = (powerAt(steadyPitch + step) - powerAt(steadyPitch - step)) ...
    / (2 * step) * pi / 180 * 1e-6;
PublishedSensitivity = published.pitchSensitivity * pi / 180 * 1e-6;

% Time constant of the uncontrolled rotor: after a small disturbance, about 63 %
% of the speed error is gone after this time. A positive value means that the
% rotor returns to its operating point without a controller.
speedStep = 1e-3; % rad/s
torqueAt = @(speed) calculateAerodynamics(turbine, WindSpeed, ...
    repmat(speed, size(WindSpeed)), steadyPitch).torque;
torqueSlope = (torqueAt(turbine.ratedRotorSpeed + speedStep) - ...
    torqueAt(turbine.ratedRotorSpeed - speedStep)) / (2 * speedStep);
TimeConstant = turbine.drivetrainInertia ./ (turbine.rotorDamping - torqueSlope);

comparison = table(WindSpeed, PublishedPitchDeg, ModelPitchDeg, DifferenceDeg, ...
    PublishedSensitivity, ModelSensitivity, TimeConstant);

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 760 640]);
layout = tiledlayout(figureHandle, 2, 1, "TileSpacing", "compact", "Padding", "compact");
title(layout, "Model and NREL report at rated rotor speed and power", ...
    "FontSize", 12, "FontWeight", "bold");
drawComparison(nexttile(layout), WindSpeed, ModelPitchDeg, PublishedPitchDeg, ...
    "Steady pitch angle (°)", "northwest");
sensitivityAxes = nexttile(layout);
drawComparison(sensitivityAxes, WindSpeed, ModelSensitivity, PublishedSensitivity, ...
    "Power change with pitch (MW/°)", "southwest");
xlabel(sensitivityAxes, "Wind speed (m/s)");

figurePath = saveExperimentOutput("turbine_operating_points", figureHandle, ...
    struct("comparison", comparison));
writetable(comparison, fullfile(projectRoot, "results", "tables", "turbine_operating_points.csv"));

fprintf("\nOperating points: model compared with the NREL report\n");
fprintf("  Aerodynamic power at %.1f m/s and 0 deg: %.3f MW, %.2f %% from rated\n", ...
    turbine.ratedWindSpeed, powerAtRatedWind * 1e-6, ...
    100 * (powerAtRatedWind / turbine.ratedMechanicalPower - 1));
fprintf("  Rated aerodynamic power is reached at %.2f m/s instead of %.1f m/s\n", ...
    modelRatedWindSpeed, turbine.ratedWindSpeed);
disp(comparison);
fprintf("  Figure: %s\n", figurePath);
end

function drawComparison(axesHandle, windSpeed, model, published, label, legendLocation)
%DRAWCOMPARISON Plot the model as a line and the report as markers.
applyPlotStyle(axesHandle);
colours = axesHandle.ColorOrder;
plot(axesHandle, windSpeed, model, "LineWidth", 1.75, "Color", colours(1, :));
plot(axesHandle, windSpeed, published, "o", "MarkerSize", 8, ...
    "MarkerFaceColor", colours(2, :), "MarkerEdgeColor", "white");
ylabel(axesHandle, label);
legend(axesHandle, ["This model", "NREL report, Table 7-1"], ...
    "Location", legendLocation, "Box", "off");
end
