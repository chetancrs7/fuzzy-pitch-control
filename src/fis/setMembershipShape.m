function config = setMembershipShape(config, shape)
%SETMEMBERSHIPSHAPE Change all membership functions through a few numbers.
%   CONFIG = SETMEMBERSHIPSHAPE(CONFIG, SHAPE) returns a copy of CONFIG, in the
%   format of fuzzyConfig, with new corners. SHAPE has one or more of these
%   fields, all on the normalised axis. Missing ones keep their value.
%
%     errorZeroWidth  - "Zero" reaches from -value to +value.
%     errorOuterStart - "Positive" starts to become true here. "Negative" is its
%                       mirror image. With 0, it starts where "Zero" peaks.
%     rateZeroWidth, rateOuterStart - The same for the error rate.
%     slowPosition    - Peak of "Increase", and the end of "Hold".
%     fastPosition    - "IncreaseFast" is completely true from here, and
%                       "Increase" ends here.
%
%   Number, type and names of the functions never change, and the left half is
%   always the mirror image of the right half. An error of zero therefore always
%   gives a command of zero. The corner where the outer input functions become
%   completely true stays where it is. Moving it has the same effect as another
%   input scale.
%
%   This function does not judge the result. validateFuzzyConfiguration does.

arguments
    config (1,1) struct
    shape (1,1) struct
end

known = getMembershipShape(config);
for name = string(fieldnames(shape)).'
    if ~isfield(known, name)
        error("fuzzyPitch:setMembershipShape:unknownField", ...
            "There is no shape value called ""%s"". Available: %s.", ...
            name, join(string(fieldnames(known)), ", "));
    end
    known.(name) = shape.(name);
end

variables = config.variables;
variables.speedError = shapeInput(variables.speedError, ...
    known.errorZeroWidth, known.errorOuterStart);
variables.errorRate = shapeInput(variables.errorRate, ...
    known.rateZeroWidth, known.rateOuterStart);

slow = known.slowPosition;
fast = known.fastPosition;
corners = {[-1, -1, -fast, -slow], [-fast, -slow, 0], [-slow, 0, slow], ...
    [0, slow, fast], [slow, fast, 1, 1]};
[variables.pitchRateCommand.membershipFunctions.parameters] = corners{:};
config.variables = variables;
end

function variable = shapeInput(variable, zeroWidth, outerStart)
%SHAPEINPUT Set the corners of the three functions of one input.
fullCorner = variable.membershipFunctions(3).parameters(2);
corners = {[-1, -1, -fullCorner, -outerStart], [-zeroWidth, 0, zeroWidth], ...
    [outerStart, fullCorner, 1, 1]};
[variable.membershipFunctions.parameters] = corners{:};
end
