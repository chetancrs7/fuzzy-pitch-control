function signals = describeSignals(controllerType)
%DESCRIBESIGNALS Every recorded signal of a closed-loop simulation.
%   SIGNALS = DESCRIBESIGNALS(CONTROLLERTYPE) returns a table with one row per
%   signal and the columns Name, Unit, Group and Description. CONTROLLERTYPE is
%   "fuzzy" or "pid", because each controller records its own inner signals.
%
%   Name is the field of the results of simulateClosedLoop. A name such as
%   "controller.integralDeg" stands for results.controller.integralDeg.
%
%   Example:
%     disp(describeSignals("pid"))

arguments
    controllerType (1,1) string {mustBeMember(controllerType, ["fuzzy", "pid"])}
end

common = [ ...
    "time", "s", "system", "Time since the start"
    "windSpeed", "m/s", "wind", "Wind speed that acts on the rotor"
    "meanWindSpeed", "m/s", "wind", "Wind speed without turbulence"
    "turbulence", "m/s", "wind", "Wind speed minus mean wind speed"
    "turbulenceIntensity", "-", "wind", "Configured standard deviation at one point, divided by the mean"
    "rotorSpeed", "rad/s", "system", "Actual rotor speed"
    "rotorSpeedRpm", "rpm", "system", "Actual rotor speed"
    "referenceRotorSpeed", "rad/s", "system", "Rotor speed to hold"
    "referenceRotorSpeedRpm", "rpm", "system", "Rotor speed to hold"
    "speedError", "rad/s", "system", "Actual rotor speed minus reference"
    "angularAcceleration", "rad/s^2", "system", "Rotor acceleration"
    "sensorNoise", "rad/s", "sensor", "Random measurement error"
    "sensorBias", "rad/s", "sensor", "Constant measurement error, while it is present"
    "measuredRotorSpeed", "rad/s", "sensor", "Actual rotor speed plus noise and bias"
    "measuredRotorSpeedRpm", "rpm", "sensor", "Actual rotor speed plus noise and bias"
    "isFilterActive", "-", "sensor", "The measurement is filtered"
    "filteredRotorSpeed", "rad/s", "sensor", "Filter output, which the controller receives"
    "filteredRotorSpeedRpm", "rpm", "sensor", "Filter output, which the controller receives"
    "measurementError", "rad/s", "sensor", "Speed that the controller receives minus actual speed"
    "controllerOutputDeg", "deg/s", "controller", "Raw output, before the limit of the controller"
    "pitchRateCommandDeg", "deg/s", "controller", "Limited output, requested from the actuator"
    "pitchRateDeg", "deg/s", "actuator", "Actual pitch rate"
    "pitchAngle", "rad", "actuator", "Actual pitch angle"
    "pitchAngleDeg", "deg", "actuator", "Actual pitch angle"
    "isRateLimited", "-", "actuator", "The command exceeded the highest pitch rate"
    "isAngleLimited", "-", "actuator", "The blades were stopped at an angle limit"
    "tipSpeedRatio", "-", "turbine", "Speed of the blade tips divided by wind speed"
    "powerCoefficient", "-", "turbine", "Share of the wind power that the rotor captures"
    "aerodynamicPower", "W", "turbine", "Power that the rotor takes from the wind"
    "aerodynamicTorque", "N*m", "turbine", "Torque of the wind on the low-speed shaft"
    "generatorTorque", "N*m", "turbine", "Braking torque on the low-speed shaft"
    "electricalPower", "W", "turbine", "Generated electrical power"];

inner = [ ...
    "time", "s", "Time of the controller update"
    "speedError", "rad/s", "Speed error that the controller calculated from the measurement"
    "speedErrorRate", "rad/s^2", "Trend of the error from two measurements"];
if controllerType == "fuzzy"
    inner = [inner
        "speedErrorNorm", "-", "First input of the fuzzy system, limited to -1 to 1"
        "errorRateNorm", "-", "Second input of the fuzzy system, limited to -1 to 1"
        "pitchRateCommandNorm", "-", "Output of the fuzzy system, from -1 to 1"
        "pitchRateCommandDeg", "deg/s", "The same output in physical units"];
else
    inner = [inner
        "filteredErrorRate", "rad/s^2", "Trend after the derivative filter"
        "proportionalDeg", "deg/s", "Proportional contribution"
        "integralDeg", "deg/s", "Integral contribution"
        "derivativeDeg", "deg/s", "Derivative contribution"
        "unlimitedCommandDeg", "deg/s", "Raw output, the sum of the contributions"
        "pitchRateCommandDeg", "deg/s", "Output after its limit"
        "isOutputLimited", "-", "The raw output exceeded the limit"
        "isIntegralHeld", "-", "Anti-windup stopped the integral"];
end
inner = ["controller." + inner(:, 1), inner(:, 2), ...
    repmat("controller", size(inner, 1), 1), inner(:, 3)];

signals = array2table([common; inner], ...
    "VariableNames", ["Name", "Unit", "Group", "Description"]);
end
