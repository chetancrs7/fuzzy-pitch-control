function environment = checkEnvironment(products)
%CHECKENVIRONMENT Report which MathWorks products this MATLAB can use.
%   ENVIRONMENT = CHECKENVIRONMENT(PRODUCTS) checks every product described
%   in PRODUCTS, a structure array in the format of projectConfig().products.
%
%   ENVIRONMENT has two fields:
%     matlabRelease - Release name, for example "R2026b".
%     products      - Table with one row per product and the variables Name,
%                     IsRequired, IsAvailable, Version and Status.
%
%   A product counts as available only when it is installed, its key function
%   is on the path and a licence is listed for it. The licence alone proves
%   nothing: LICENSE("test",...) can return true for a product that is not
%   installed. A listed licence can also still fail when MATLAB checks it
%   out, so this function never claims that a licence is valid.

arguments
    products (1,:) struct
end

productCount = numel(products);
Name = strings(productCount, 1);
IsRequired = false(productCount, 1);
IsAvailable = false(productCount, 1);
Version = strings(productCount, 1);
Status = strings(productCount, 1);

for index = 1:productCount
    product = products(index);
    Name(index) = product.name;
    IsRequired(index) = product.isRequired;

    installedProduct = ver(product.folderName);
    if isempty(installedProduct)
        Version(index) = "-";
        Status(index) = "Not installed";
        continue
    end

    Version(index) = installedProduct(1).Version;
    if isempty(which(product.keyFunction))
        Status(index) = "Installed, but " + product.keyFunction + " was not found";
    elseif ~license("test", product.licenseFeature)
        Status(index) = "Installed, but no licence is listed";
    else
        IsAvailable(index) = true;
        Status(index) = "Available";
    end
end

environment.matlabRelease = "R" + version("-release");
environment.products = table(Name, IsRequired, IsAvailable, Version, Status);
end
