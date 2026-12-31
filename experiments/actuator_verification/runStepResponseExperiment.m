function results = runStepResponseExperiment()
%RUNSTEPRESPONSEEXPERIMENT Experiment F: effect of the time constant.

% Make the project functions available when the session is not initialised.
if isempty(which("getPitchActuatorParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

timeConstants = [0.1 0.3 0.5];                              % s, the middle value is the default
stepTime = 0.5;                                             % s
requestDeg = 5;                                             % deg/s
duration = 3.5;                                             % s
request = createInputProfile([0 stepTime], [0 requestDeg], "previous");

config = actuatorConfig();
for index = 1:3
    config.assumed.timeConstant = timeConstants(index);
    results(index) = simulatePitchActuator(getPitchActuatorParameters(config), ...
        request, duration, InitialPitchAngle=deg2rad(10)); %#ok<AGROW>
end

figureHandle = drawStepResponses(results, timeConstants);
figurePath = saveExperimentOutput("actuator_step_response", figureHandle, ...
    struct("results", results, "timeConstants", timeConstants));

fprintf("\nExperiment F: step to %d deg/s for three time constants\n", requestDeg);
idealAngle = results(1).pitchAngleDeg(1) + requestDeg * (duration - stepTime);
for index = 1:3
    simulation = results(index);
    share = simulation.pitchRateDeg / requestDeg;
    fprintf("  %.1f s: 63 %% of the request after %.2f s, 95 %% after %.2f s, " + ...
        "final angle %.2f deg behind an ideal actuator\n", timeConstants(index), ...
        simulation.time(find(share >= 1 - exp(-1) - 1e-6, 1)) - stepTime, ...
        simulation.time(find(share >= 0.95, 1)) - stepTime, ...
        idealAngle - simulation.pitchAngleDeg(end));
end
fprintf("  Figure: %s\n", figurePath);
end

function figureHandle = drawStepResponses(results, timeConstants)
%DRAWSTEPRESPONSES Compare the responses with the request.
time = results(1).time;
request = results(1).requestedPitchRateDeg;
requestedAngle = results(1).pitchAngleDeg(1) + [0; cumsum(request(1:end-1) .* diff(time))];

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 760 560]);
layout = tiledlayout(figureHandle, 2, 1, "TileSpacing", "compact", "Padding", "compact");
title(layout, "F: response to a step request (actuator alone)", ...
    "FontSize", 12, "FontWeight", "bold");

rateAxes = nexttile(layout);
applyPlotStyle(rateAxes);
angleAxes = nexttile(layout);
applyPlotStyle(angleAxes);
for index = 1:numel(results)
    rateLines(index) = plot(rateAxes, time, results(index).pitchRateDeg, "LineWidth", 1.75); %#ok<AGROW>
    plot(angleAxes, time, results(index).pitchAngleDeg, "LineWidth", 1.75);
end
requestLine = stairs(rateAxes, time, request, "--", "LineWidth", 1.25, "Color", [0.3 0.3 0.3]);
plot(angleAxes, time, requestedAngle, "--", "LineWidth", 1.25, "Color", [0.3 0.3 0.3]);
ylim(rateAxes, [-0.4 5.6]);
ylabel(rateAxes, "Pitch rate (°/s)");
ylabel(angleAxes, "Pitch angle (°)");
xlabel(angleAxes, "Time (s)");

legendHandle = legend(rateAxes, [rateLines, requestLine], ...
    [compose("time constant %.1f s", timeConstants), "request without any lag"], ...
    "Orientation", "horizontal", "Box", "off");
legendHandle.Layout.Tile = "south";
end
