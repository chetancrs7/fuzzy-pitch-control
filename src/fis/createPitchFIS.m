function fis = createPitchFIS(config, actuatorSettings)
%CREATEPITCHFIS Build the Type-1 Mamdani system for blade pitch control.
%   FIS = CREATEPITCHFIS() uses the values from fuzzyConfig.
%   FIS = CREATEPITCHFIS(CONFIG) uses a changed copy of them.
%   FIS = CREATEPITCHFIS(CONFIG, ACTUATORSETTINGS) checks the scaling against a
%   changed copy of actuatorConfig.
%
%   FIS is a mamfis object from Fuzzy Logic Toolbox with
%     speed_error_norm        - input, normalised rotor speed error
%     error_rate_norm         - input, normalised rate of the speed error
%     pitch_rate_command_norm - output, normalised pitch-rate command
%
%   and one rule for each of the nine combinations of the inputs.
%
%   Example: a rotor that is too fast at a constant speed.
%     fis = createPitchFIS();
%     commandNorm = evalfis(fis, [0.5 0]);    % [speed error, error rate]
%     commandDeg = scalePitchRateOutput(fuzzyConfig(), commandNorm);
%
%   createFuzzyController uses this system in the closed loop.

arguments
    config (1,1) struct = fuzzyConfig()
    actuatorSettings (1,1) struct = actuatorConfig()
end

validateFuzzyConfiguration(config, actuatorSettings);
if isempty(which("mamfis"))
    error("fuzzyPitch:createPitchFIS:missingToolbox", ...
        "Fuzzy Logic Toolbox is not installed in this MATLAB release. Run main to see the products.");
end

inference = config.inference;
fis = mamfis( ...
    "Name", config.systemName, ...
    "AndMethod", inference.andMethod, ...
    "OrMethod", inference.orMethod, ...
    "ImplicationMethod", inference.implicationMethod, ...
    "AggregationMethod", inference.aggregationMethod, ...
    "DefuzzificationMethod", inference.defuzzificationMethod);

% The order of the inputs is the column order that EVALFIS expects.
for variable = [config.variables.speedError, config.variables.errorRate]
    fis = addInput(fis, variable.range, "Name", variable.name);
    fis = addMembershipFunctions(fis, variable);
end
output = config.variables.pitchRateCommand;
fis = addOutput(fis, output.range, "Name", output.name);
fis = addMembershipFunctions(fis, output);
fis = addPitchRules(fis, config);
end

function fis = addMembershipFunctions(fis, variable)
%ADDMEMBERSHIPFUNCTIONS Add every membership function of one variable.
for membershipFunction = variable.membershipFunctions
    fis = addMF(fis, variable.name, membershipFunction.type, ...
        membershipFunction.parameters, "Name", membershipFunction.name);
end
end
