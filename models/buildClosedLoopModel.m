function modelName = buildClosedLoopModel(scenario)
%BUILDCLOSEDLOOPMODEL Simulink version of the fuzzy pitch control loop.
%   MODELNAME = BUILDCLOSEDLOOPMODEL(SCENARIO) creates the model in memory for
%   one element of simulationConfig().scenarios, ready to simulate or open.
%   Nothing is saved to disk. Simulink and Fuzzy Logic Toolbox are required. The
%   model has no turbulence and no sensor errors, so it rejects scenarios that
%   use them.
%
%   The model has one subsystem per module: turbine, fuzzy controller and pitch
%   actuator. It uses standard blocks, and reads every value from the same
%   configuration as the MATLAB simulation through its model workspace.
%
%   sim(MODELNAME).yout has one row per controller update and four columns:
%     rotor speed (rad/s), pitch-rate command (deg/s), pitch angle (rad) and
%     actual pitch rate (rad/s).
%
%   Example:
%     modelName = buildClosedLoopModel(simulationConfig().scenarios(2));
%     open_system(modelName)
%     output = sim(modelName);
%     plot(output.tout, output.yout(:, 1) * 60 / (2 * pi))
%     close_system(modelName, 0)          % without saving

arguments
    scenario (1,1) struct
end

if isempty(which("simulink")) || isempty(which("mamfis"))
    error("fuzzyPitch:buildClosedLoopModel:missingProduct", ...
        "The model needs Simulink and Fuzzy Logic Toolbox. Run main to see the products.");
end

sensor = scenario.sensor;
if scenario.turbulence.isEnabled || sensor.noise.isEnabled || sensor.bias.value ~= 0 || ...
        sensor.filter.isEnabled
    error("fuzzyPitch:buildClosedLoopModel:unsupportedDisturbance", ...
        "The Simulink model supports neither turbulence nor sensor errors. " + ...
        "Use simulateExperiment for the scenario ""%s"".", scenario.name);
end

modelName = "fuzzy_pitch_closed_loop";
if bdIsLoaded(modelName)
    close_system(modelName, 0);
end
load_system("simulink");
load_system("fuzblock");
new_system(modelName);
storeParameters(modelName, scenario);

addTurbine(modelName + "/Turbine");
addFuzzyController(modelName + "/Fuzzy controller");
addPitchActuator(modelName + "/Pitch actuator");
connectLoop(modelName);

% A new model counts as unsaved. Nothing is lost when it is closed, so it
% should not ask. Simulink sets the mark again after a simulation.
set_param(modelName, "Dirty", "off");
end

function storeParameters(modelName, scenario)
%STOREPARAMETERS Give the model its values and solver settings.
turbine = getTurbineParameters();
controllerConfig = fuzzyConfig();
timeStep = simulationConfig().timeStep;
wind = createWindProfile(scenario.windType, scenario.windSpeeds, ...
    StartTime=scenario.startTime, RampDuration=scenario.rampDuration);
initialRotorSpeed = scenario.initialSpeedRatio * turbine.ratedRotorSpeed;
initialPitchAngle = findSteadyPitchAngle(turbine, wind.valueAt(0));

% Blocks cannot read the interpolant itself, but they can use its table.
table = turbine.rotorPerformance.interpolant;
turbine.tipSpeedRatios = table.GridVectors{1};
turbine.pitchAngles = table.GridVectors{2};
turbine.powerCoefficients = table.Values;
turbine = rmfield(turbine, "rotorPerformance");

workspace = get_param(modelName, "ModelWorkspace");
assignin(workspace, "turbine", turbine);
assignin(workspace, "actuator", getPitchActuatorParameters());
assignin(workspace, "scaling", controllerConfig.scaling);
assignin(workspace, "fis", createPitchFIS(controllerConfig));
assignin(workspace, "timeStep", timeStep);
assignin(workspace, "initialRotorSpeed", initialRotorSpeed);
assignin(workspace, "initialPitchAngle", initialPitchAngle);
assignin(workspace, "windData", describeWind(wind, scenario.duration));

% The solver may take shorter steps than the controller. The results are
% returned at the controller updates only.
set_param(modelName, "SolverType", "Variable-step", "Solver", "ode45", ...
    "RelTol", "1e-8", "AbsTol", "1e-10", "MaxStep", "timeStep", ...
    "StopTime", string(scenario.duration), "SaveFormat", "Array", ...
    "OutputOption", "SpecifiedOutputTimes", ...
    "OutputTimes", sprintf("0:timeStep:%g", scenario.duration), ...
    "ReturnWorkspaceOutputs", "on");
end

function data = describeWind(wind, duration)
%DESCRIBEWIND Wind as [time, speed] rows for the From Workspace block.
%   Two rows with the same time describe a sudden change.
times = unique([0; wind.time; duration]);
data = [times, wind.valueAt(times)];
if wind.method ~= "linear"
    % The speed just before each moment, where the profile may jump.
    justBefore = [times(2:end), wind.valueAt(times(2:end) - 1e-9)];
    data = sortrows([data, ones(numel(times), 1); justBefore, zeros(numel(times) - 1, 1)], [1 3]);
    data = data(:, 1:2);
end
end

function addTurbine(path)
%ADDTURBINE Aerodynamic torque from the table, and the torque balance.
%   J * domega/dt = Ta - Tg - B*omega, with Ta = 1/2 * rho * A * v^3 * Cp / omega
startSubsystem(path, ["wind speed", "pitch angle"], "rotor speed");
add(path, "Math Operations/Gain", "radius", "Gain", "turbine.rotorRadius");
add(path, "Math Operations/Divide", "tip-speed ratio", "Inputs", "*/");
add(path, "Lookup Tables/2-D Lookup Table", "power coefficient", ...
    "BreakpointsForDimension1", "turbine.tipSpeedRatios", ...
    "BreakpointsForDimension2", "turbine.pitchAngles", ...
    "Table", "turbine.powerCoefficients", ...
    "InterpMethod", "Akima spline", "ExtrapMethod", "Clip", ...
    "DiagnosticForOutOfRangeInput", "Error");
add(path, "Math Operations/Math Function", "wind cubed", "Operator", "pow");
add(path, "Sources/Constant", "three", "Value", "3");
add(path, "Math Operations/Gain", "half density times area", ...
    "Gain", "0.5 * turbine.airDensity * turbine.sweptArea");
add(path, "Math Operations/Divide", "aerodynamic torque", "Inputs", "**/");
add(path, "Sources/Constant", "generator torque", "Value", "turbine.generatorTorque");
add(path, "Math Operations/Gain", "loss torque", "Gain", "turbine.rotorDamping");
add(path, "Math Operations/Add", "torque balance", "Inputs", "+--");
add(path, "Math Operations/Gain", "inverse inertia", "Gain", "1 / turbine.drivetrainInertia");
add(path, "Continuous/Integrator", "rotor dynamics", "InitialCondition", "initialRotorSpeed");

connect(path, ["rotor dynamics/1", "radius/1"; "radius/1", "tip-speed ratio/1"; ...
    "wind speed/1", "tip-speed ratio/2"; "tip-speed ratio/1", "power coefficient/1"; ...
    "pitch angle/1", "power coefficient/2"; "wind speed/1", "wind cubed/1"; ...
    "three/1", "wind cubed/2"; "wind cubed/1", "half density times area/1"; ...
    "half density times area/1", "aerodynamic torque/1"; ...
    "power coefficient/1", "aerodynamic torque/2"; ...
    "rotor dynamics/1", "aerodynamic torque/3"; ...
    "aerodynamic torque/1", "torque balance/1"; "generator torque/1", "torque balance/2"; ...
    "rotor dynamics/1", "loss torque/1"; "loss torque/1", "torque balance/3"; ...
    "torque balance/1", "inverse inertia/1"; "inverse inertia/1", "rotor dynamics/1"; ...
    "rotor dynamics/1", "rotor speed/1"]);
end

function addFuzzyController(path)
%ADDFUZZYCONTROLLER Error, trend, normalisation, fuzzy system and scaling.
startSubsystem(path, "rotor speed", "pitch-rate command");
add(path, "Discrete/Zero-Order Hold", "sample", "SampleTime", "timeStep");
add(path, "Sources/Constant", "reference speed", "Value", "turbine.ratedRotorSpeed");
add(path, "Math Operations/Subtract", "speed error");
% The first error is also the previous one, so the first trend is zero.
add(path, "Discrete/Discrete Derivative", "error rate", "gainval", "1", ...
    "ICPrevScaledInput", "(initialRotorSpeed - turbine.ratedRotorSpeed) / timeStep");
add(path, "Math Operations/Gain", "normalise error", "Gain", "1 / scaling.maxSpeedError");
add(path, "Math Operations/Gain", "normalise rate", "Gain", "1 / scaling.maxSpeedErrorRate");
add(path, "Discontinuities/Saturation", "limit error", "UpperLimit", "1", "LowerLimit", "-1");
add(path, "Discontinuities/Saturation", "limit rate", "UpperLimit", "1", "LowerLimit", "-1");
add(path, "Signal Routing/Mux", "both inputs", "Inputs", "2");
library = find_system("fuzblock", "SearchDepth", 1, "Regexp", "on", ...
    "Name", "^Fuzzy Logic\s+Controller$");
add_block(library{1}, path + "/fuzzy system", "FIS", "fis");
add(path, "Math Operations/Gain", "scale output", "Gain", "scaling.pitchRateScaleDeg");

connect(path, ["rotor speed/1", "sample/1"; "sample/1", "speed error/1"; ...
    "reference speed/1", "speed error/2"; "speed error/1", "normalise error/1"; ...
    "speed error/1", "error rate/1"; "error rate/1", "normalise rate/1"; ...
    "normalise error/1", "limit error/1"; "normalise rate/1", "limit rate/1"; ...
    "limit error/1", "both inputs/1"; "limit rate/1", "both inputs/2"; ...
    "both inputs/1", "fuzzy system/1"; "fuzzy system/1", "scale output/1"; ...
    "scale output/1", "pitch-rate command/1"]);
end

function addPitchActuator(path)
%ADDPITCHACTUATOR Rate limit, first-order lag and angle limits.
startSubsystem(path, "pitch-rate command", ["pitch angle", "pitch rate"]);
add(path, "Math Operations/Gain", "deg to rad", "Gain", "pi / 180");
add(path, "Discontinuities/Saturation", "rate limit", ...
    "UpperLimit", "actuator.maxPitchRate", "LowerLimit", "-actuator.maxPitchRate");
add(path, "Math Operations/Subtract", "rate difference");
add(path, "Math Operations/Gain", "inverse time constant", "Gain", "1 / actuator.timeConstant");
add(path, "Continuous/Integrator, Second-Order Limited", "blade motion", ...
    "ICX", "initialPitchAngle", "ICDXDT", "0", ...
    "UpperLimitX", "actuator.maxPitchAngle", "LowerLimitX", "actuator.minPitchAngle", ...
    "ReinitDXDTwhenXreachesSaturation", "on");

connect(path, ["pitch-rate command/1", "deg to rad/1"; "deg to rad/1", "rate limit/1"; ...
    "rate limit/1", "rate difference/1"; "blade motion/2", "rate difference/2"; ...
    "rate difference/1", "inverse time constant/1"; "inverse time constant/1", "blade motion/1"; ...
    "blade motion/1", "pitch angle/1"; "blade motion/2", "pitch rate/1"]);
end

function connectLoop(modelName)
%CONNECTLOOP Close the feedback loop on the top level.
add(modelName, "Sources/From Workspace", "Wind", "VariableName", "windData", ...
    "SampleTime", "0", "OutputAfterFinalValue", "Holding final value");
outputs = ["rotor speed (rad//s)", "pitch-rate command (deg//s)", ...
    "pitch angle (rad)", "pitch rate (rad//s)"];
for name = outputs
    add(modelName, "Sinks/Out1", name);
end

positions = {"Wind", [30 60 100 100]; "Turbine", [160 50 290 140]; ...
    "Fuzzy controller", [370 65 500 125]; "Pitch actuator", [580 50 710 140]; ...
    outputs(1), [820 -25 850 -11]; outputs(2), [820 15 850 29]; ...
    outputs(3), [820 65 850 79]; outputs(4), [820 111 850 125]};
for row = 1:size(positions, 1)
    set_param(modelName + "/" + positions{row, 1}, "Position", positions{row, 2});
end

connect(modelName, ["Wind/1", "Turbine/1"; "Turbine/1", "Fuzzy controller/1"; ...
    "Fuzzy controller/1", "Pitch actuator/1"; "Pitch actuator/1", "Turbine/2"; ...
    "Turbine/1", outputs(1) + "/1"; "Fuzzy controller/1", outputs(2) + "/1"; ...
    "Pitch actuator/1", outputs(3) + "/1"; "Pitch actuator/2", outputs(4) + "/1"]);
end

function startSubsystem(path, inputs, outputs)
%STARTSUBSYSTEM Create an empty subsystem with named inputs and outputs.
add_block("simulink/Ports & Subsystems/Subsystem", path);
Simulink.SubSystem.deleteContents(path);
set_param(path, "ContentPreviewEnabled", "off");
for name = inputs
    add(path, "Sources/In1", name);
end
for name = outputs
    add(path, "Sinks/Out1", name);
end
end

function add(path, libraryBlock, name, varargin)
%ADD Add one block from the Simulink library with its settings.
add_block("simulink/" + libraryBlock, path + "/" + name, varargin{:});
end

function connect(path, lines)
%CONNECT Draw one line for each row of [source, destination] ports.
for row = 1:size(lines, 1)
    add_line(path, lines(row, 1), lines(row, 2), "autorouting", "smart");
end
if contains(path, "/")
    arrangeSubsystem(path);
end
end

function arrangeSubsystem(path)
%ARRANGESUBSYSTEM Let Simulink place the blocks, then shrink the large gains.
Simulink.BlockDiagram.arrangeSystem(path);
for block = find_system(path, "SearchDepth", 1, "BlockType", "Gain").'
    position = get_param(block{1}, "Position");
    centre = round([mean(position([1 3])), mean(position([2 4]))]);
    set_param(block{1}, "Position", [centre - [30 25], centre + [30 25]]);
end
end
