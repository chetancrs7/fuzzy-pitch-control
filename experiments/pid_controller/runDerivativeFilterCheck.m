function runDerivativeFilterCheck()
%RUNDERIVATIVEFILTERCHECK Benefit and price of the derivative filter.
%   Part 1 gives the controller one wrong measurement and shows what reaches
%   the command. Part 2 repeats it for a real change of the speed, which the
%   filter reports late. Part 3 shows what the delay costs in the closed loop.
%   No noise is simulated.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

sampleTime = simulationConfig().timeStep;
time = (-20:60).' * sampleTime;
wrongValue = zeros(size(time));
wrongValue(time == 0) = 0.01;               % rpm, a single wrong measurement
realChange = 0.1 * max(time, 0);            % rpm, the rotor speeds up by 0.1 rpm/s

fprintf("\nDerivative filter, derivative contribution to the command\n");
fprintf("  %-12s %34s %30s\n", "Filter time", "One measurement wrong by 0.01 rpm", "Real change, 90 % reached after");
filterTimes = [0 0.05 0.1 0.2 0.3];
responses = zeros(numel(time), numel(filterTimes), 2);
for column = 1:numel(filterTimes)
    responses(:, column, 1) = findDerivativePart(time, wrongValue, filterTimes(column));
    responses(:, column, 2) = findDerivativePart(time, realChange, filterTimes(column));
    finalValue = pidConfig().gains.derivative * 0.1 * 2 * pi / 60;
    reached = time(find(responses(:, column, 2) >= 0.9 * finalValue, 1));
    fprintf("  %-5g s %31.2f deg/s %26.3f s\n", filterTimes(column), ...
        max(abs(responses(:, column, 1))), reached);
end

compareClosedLoops(filterTimes);

shown = [1 3];
figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 1000 400]);
layout = tiledlayout(figureHandle, 1, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, "Derivative contribution with and without filter", "FontSize", 12, "FontWeight", "bold");
panelTitles = ["One wrong measurement of 0.01 rpm", "Rotor really speeds up by 0.1 rpm/s"];
for panel = 1:2
    axesHandle = nexttile(layout);
    applyPlotStyle(axesHandle);
    stairs(axesHandle, time, responses(:, shown, panel), "LineWidth", 1.75);
    title(axesHandle, panelTitles(panel), "FontSize", 10, "FontWeight", "normal");
    xlabel(axesHandle, "Time (s)");
    ylabel(axesHandle, "Pitch rate (°/s)");
    xlim(axesHandle, [-0.1 0.7]);
    legend(axesHandle, ["Without filter", "Filter time 0.1 s"], "Location", "best", "Box", "off");
end
figurePath = saveExperimentOutput("pid_derivative_filter", figureHandle, ...
    struct("time", time, "filterTimes", filterTimes, "responses", responses));
fprintf("  Figure: %s\n", figurePath);
end

function derivativeDeg = findDerivativePart(time, speedErrorRpm, filterTime)
%FINDDERIVATIVEPART Derivative contribution for a prescribed speed error.
config = pidConfig();
config.derivativeFilterTime = filterTime;
controller = createPidController(config);
reference = getTurbineParameters().ratedRotorSpeed;

state = controller.initialState;
derivativeDeg = zeros(size(time));
for index = 1:numel(time)
    state = controller.update(state, reference + speedErrorRpm(index) * 2 * pi / 60, ...
        reference, time(index));
    derivativeDeg(index) = state.derivativeDeg;
end
end

function compareClosedLoops(filterTimes)
%COMPARECLOSEDLOOPS Damping and blade travel with different filters.
turbine = getTurbineParameters();
actuator = getPitchActuatorParameters();
wind = createWindProfile("step", [24 25], StartTime=5);
fprintf("\n  %-12s %16s %16s %34s\n", "Filter time", "Damping, 12 m/s", "Damping, 25 m/s", ...
    "Blade travel, 24 to 25 m/s");
for filterTime = filterTimes
    config = pidConfig();
    config.derivativeFilterTime = filterTime;
    damping = calculateLoopDamping(linearizeTurbine(turbine, [12 25]), config, actuator);
    results = simulateClosedLoop(turbine, actuator, createPidController(config), wind, 45);
    fprintf("  %-5g s %16.2f %16.2f %28.2f deg\n", filterTime, damping, ...
        sum(abs(diff(results.pitchAngleDeg))));
end
end
