function fis = addPitchRules(fis, config)
%ADDPITCHRULES Add the rule base of the pitch controller to a fuzzy system.
%   FIS = ADDPITCHRULES(FIS, CONFIG) adds one rule for each entry of
%   CONFIG.rules.commands, in the format of fuzzyConfig:
%
%     IF speed error is <row> AND error rate is <column> THEN command is <entry>
%
%   createPitchFIS calls this function after it has validated CONFIG and added
%   the variables. Rules refer to membership functions by name, so MATLAB stops
%   with an error if a name does not exist. AND uses the method that is set in
%   the fuzzy system.

arguments
    fis (1,1) mamfis
    config (1,1) struct
end

if ~isempty(fis.Rules)
    error("fuzzyPitch:addPitchRules:rulesExist", ...
        "The fuzzy system already has %d rules. Build a new one with createPitchFIS.", ...
        numel(fis.Rules));
end

speedError = config.variables.speedError;
errorRate = config.variables.errorRate;
output = config.variables.pitchRateCommand;
[rowCount, columnCount] = size(config.rules.commands);

rules = strings(rowCount, columnCount);
for row = 1:rowCount
    for column = 1:columnCount
        rules(row, column) = compose("%s==%s & %s==%s => %s=%s (%.15g)", ...
            speedError.name, speedError.membershipFunctions(row).name, ...
            errorRate.name, errorRate.membershipFunctions(column).name, ...
            output.name, config.rules.commands(row, column), ...
            config.rules.weights(row, column));
    end
end

% Transposing keeps the reading order of the matrix: row by row.
fis = addRule(fis, reshape(rules.', 1, []));
end
