
clc;
clear;
close all;

%% 1. Select folder
folderPath = uigetdir(pwd, 'Select OpenFAST OUT Files');

if folderPath == 0
    return;
end

files = dir(fullfile(folderPath, '*.out'));

if isempty(files)
    error('No .out files found!');
end

%% 2. Settings
ignoreInitialTime = 100;  % Ignore first 100 seconds
minWindSpeed = 0.5;       % Exclude zero/very low wind speeds

AllVelocity = [];
AllPower = [];
AllTime = [];
FileNumber = [];

%% 3. Read all simulation files
for k = 1:length(files)

    filePath = fullfile(folderPath, files(k).name);

    fprintf('Reading: %s\n', files(k).name);

    fid = fopen(filePath, 'r');

    if fid == -1
        warning('Cannot open file: %s', files(k).name);
        continue;
    end

    % Read OpenFAST header
    header = cell(8,1);

    for j = 1:8
        header{j} = fgetl(fid);
    end

    fclose(fid);

    % Channel names
    channelNames = strsplit(strtrim(header{7}));

    velocityIndex = find(strcmp(channelNames,'Wind1VelX'),1);
    powerIndex = find(strcmp(channelNames,'GenPwr'),1);

    if isempty(velocityIndex) || isempty(powerIndex)
        warning('Channels missing in: %s',files(k).name);
        continue;
    end

    %% Read numerical data
    data = readmatrix(filePath, ...
        'FileType','text', ...
        'NumHeaderLines',8);

    if isempty(data) || size(data,2) < max(velocityIndex,powerIndex)
        warning('Invalid data in: %s',files(k).name);
        continue;
    end

    time = data(:,1);
    velocity = data(:,velocityIndex);
    power = data(:,powerIndex);

    %% Filter data
    valid = time >= ignoreInitialTime & ...
            velocity >= minWindSpeed & ...
            isfinite(velocity) & ...
            isfinite(power);

    time = time(valid);
    velocity = velocity(valid);
    power = power(valid);

    %% Append ALL points (no averaging)
    AllVelocity = [AllVelocity; velocity];
    AllPower = [AllPower; power];
    AllTime = [AllTime; time];

    FileNumber = [FileNumber; ...
        repmat(k,length(velocity),1)];

end

%% 4. Check data
if isempty(AllVelocity)
    error('No valid data found!');
end

%% 5. Sort data by wind velocity
[AllVelocity, sortIndex] = sort(AllVelocity);

AllPower = AllPower(sortIndex);
AllTime = AllTime(sortIndex);
FileNumber = FileNumber(sortIndex);

%% 6. Plot all raw points
figure('Color','w');

scatter(AllVelocity,AllPower,8,'filled');

grid on;

xlabel('Wind Velocity X (m/s)');
ylabel('Generator Power (kW)');

title('OPTIMUS 8 MW - All Raw Power Curve Points');

set(gca,'FontSize',12);

%% 7. Export all points to Excel
Results = table( ...
    FileNumber, ...
    AllTime, ...
    AllVelocity, ...
    AllPower, ...
    'VariableNames', ...
    {'SimulationNumber','Time_s', ...
     'Wind1VelX_ms','GenPwr_kW'});

excelFile = fullfile(folderPath, ...
    'OPTIMUS_All_Raw_Power_Points.xlsx');

writetable(Results,excelFile, ...
    'Sheet','All Raw Points');

%% 8. Create Excel scatter chart
try

    Excel = actxserver('Excel.Application');
    Excel.Visible = false;

    Workbook = Excel.Workbooks.Open(excelFile);
    Sheet = Workbook.Sheets.Item('All Raw Points');

    lastRow = height(Results)+1;

    ChartObj = Sheet.ChartObjects.Add(450,20,600,350);
    Chart = ChartObj.Chart;

    Chart.ChartType = 75; % XY Scatter

    Series = Chart.SeriesCollection.NewSeries;

    Series.XValues = Sheet.Range(['C2:C',num2str(lastRow)]);
    Series.Values = Sheet.Range(['D2:D',num2str(lastRow)]);

    Series.Name = 'All Raw Data Points';

    Chart.HasTitle = true;
    Chart.ChartTitle.Text = 'OPTIMUS 8 MW - Power Curve';

    Chart.Axes(1).HasTitle = true;
    Chart.Axes(1).AxisTitle.Text = 'Wind Velocity (m/s)';

    Chart.Axes(2).HasTitle = true;
    Chart.Axes(2).AxisTitle.Text = 'Generator Power (kW)';

    Workbook.Save;
    Workbook.Close;
    Excel.Quit;

    delete(Excel);

catch ME
    warning('Excel chart creation failed: %s',ME.message);
end

fprintf('\nAll raw points exported successfully!\n');
fprintf('Total points: %d\n',length(AllVelocity));
fprintf('Excel file: %s\n',excelFile);
