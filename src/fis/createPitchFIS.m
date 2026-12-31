function fis = createPitchFIS(config)
%CREATEPITCHFIS Build the Type-1 Mamdani system for blade pitch control.
%   FIS = CREATEPITCHFIS() uses the values from fuzzyConfig.
%   FIS = CREATEPITCHFIS(CONFIG) uses a changed copy of them.
%
%   FIS is a mamfis object from Fuzzy Logic Toolbox with
%     speed_error_norm        - input, normalised rotor speed error
%     error_rate_norm         - input, normalised rate of the speed error
%     pitch_rate_command_norm - output, normalised pitch-rate command
%
%   IMPORTANT: The system has no rules yet, so it cannot make any decision.
%   EVALFIS stops with an error until a rule base is added.

arguments
    config (1,1) struct = fuzzyConfig()
end

validateFuzzyConfiguration(config);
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
end

function fis = addMembershipFunctions(fis, variable)
%ADDMEMBERSHIPFUNCTIONS Add every membership function of one variable.
for membershipFunction = variable.membershipFunctions
    fis = addMF(fis, variable.name, membershipFunction.type, ...
        membershipFunction.parameters, "Name", membershipFunction.name);
end
end
