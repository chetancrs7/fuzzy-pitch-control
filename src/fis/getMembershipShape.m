function shape = getMembershipShape(config)
%GETMEMBERSHIPSHAPE Describe the membership functions with six numbers.
%   SHAPE = GETMEMBERSHIPSHAPE(CONFIG) reads the numbers that setMembershipShape
%   writes from a structure in the format of fuzzyConfig. setMembershipShape
%   explains them.

arguments
    config (1,1) struct
end

variables = config.variables;
shape.errorZeroWidth = variables.speedError.membershipFunctions(2).parameters(3);
shape.errorOuterStart = variables.speedError.membershipFunctions(3).parameters(1);
shape.rateZeroWidth = variables.errorRate.membershipFunctions(2).parameters(3);
shape.rateOuterStart = variables.errorRate.membershipFunctions(3).parameters(1);
shape.slowPosition = variables.pitchRateCommand.membershipFunctions(4).parameters(2);
shape.fastPosition = variables.pitchRateCommand.membershipFunctions(5).parameters(2);
end
