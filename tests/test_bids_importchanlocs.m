function test_bids_importchanlocs
    disp(which('bids_importchanlocs'));
    disp(which('pop_importbids'));
    folder = tempname;
    mkdir(folder);
    cleanup = onCleanup(@() rmdir(folder, 's'));
    channelFile = fullfile(folder, 'control_channels.tsv');
    elecFile    = fullfile(folder, 'absent_electrodes.tsv');
    header      = 'name\ttype\tunits\treference\tstatus\n';
    existing    = struct('labels', {'C3' 'C4'}, 'ref', {'Fz' 'Fz'});

    % 1, the issue
    checkImport(channelFile, elecFile, [header 'C3\tEEG\tuV\tCz\tgood\nC4\tEEG\tuV\tCz\tbad\n'], [], ...
        {'Cz' 'Cz'}, {'good' 'bad'});
    % 2, crossed references
    checkImport(channelFile, elecFile, [header 'C1\tEEG\tuV\tC2\tgood\nC2\tEEG\tuV\tC1\tgood\n'], [], ...
        {'C2' 'C1'}, {'good' 'good'});
    % 3, reference column after status
    checkImport(channelFile, elecFile, ['name\ttype\tunits\tstatus\treference\n' ...
        'C3\tEEG\tuV\tgood\tCz\nC4\tEEG\tuV\tbad\tCz\n'], [], {'Cz' 'Cz'}, {'good' 'bad'});
    % 4, n/a keeps the existing reference
    checkImport(channelFile, elecFile, [header 'C3\tEEG\tuV\tn/a\tgood\nC4\tEEG\tuV\tCz\tbad\n'], existing, ...
        {'Fz' 'Cz'}, {'good' 'bad'});
    % 5, a blank cell keeps the existing reference
    checkImport(channelFile, elecFile, [header 'C3\tEEG\tuV\t\tgood\nC4\tEEG\tuV\tCz\tbad\n'], existing, ...
        {'Fz' 'Cz'}, {'good' 'bad'});
    % 6, all n/a keeps the existing references
    checkImport(channelFile, elecFile, [header 'C3\tEEG\tuV\tn/a\tgood\nC4\tEEG\tuV\tn/a\tbad\n'], existing, ...
        {'Fz' 'Fz'}, {'good' 'bad'});
    % 7, all n/a and nothing before
    checkImport(channelFile, elecFile, [header 'C3\tEEG\tuV\tn/a\tgood\nC4\tEEG\tuV\tn/a\tbad\n'], [], ...
        {'' ''}, {'good' 'bad'});
    % 8, no reference column
    checkImport(channelFile, elecFile, ['name\ttype\tunits\tstatus\n' ...
        'C3\tEEG\tuV\tgood\nC4\tEEG\tuV\tbad\n'], existing, {'Fz' 'Fz'}, {'good' 'bad'});

    % 9, pop_importbids without electrodes.tsv (standard template lookup)
    checkBidsImport(fullfile(folder, 'bids_std'), {'C3' 'C4' 'Pz'}, ...
        '{"TaskName":"rest","SamplingFrequency":100}', ...
        ['name\ttype\tunits\treference\tstatus\tstatus_description\n' ...
         'C3\tEEG\tuV\tCz\tgood\tn/a\nC4\tEEG\tuV\tCz\tbad\tnoisy\nPz\tEEG\tuV\tCz\tgood\tn/a\n'], ...
        {'Cz' 'Cz' 'Cz'}, {'good' 'bad' 'good'}, {'n/a' 'noisy' 'n/a'});

    % 10, pop_importbids without electrodes.tsv (EGI template lookup)
    egiNames    = arrayfun(@(k) sprintf('E%d', k), 1:32, 'UniformOutput', false);
    egiStatuses = repmat({'good'}, 1, 32);
    egiStatuses{2} = 'bad';
    egiLines = cell(1, 32);
    for k = 1:32
        egiLines{k} = sprintf('E%d\tEEG\tuV\tCz\t%s\n', k, egiStatuses{k});
    end
    checkBidsImport(fullfile(folder, 'bids_egi'), egiNames, ...
        '{"TaskName":"rest","SamplingFrequency":100,"Manufacturer":"EGI"}', ...
        [header [egiLines{:}]], repmat({'Cz'}, 1, 32), egiStatuses, {});

    % 11, pop_importbids without electrodes.tsv when reference is all n/a keeps EEG.ref common and status
    checkBidsImport(fullfile(folder, 'bids_na'), {'C3' 'C4' 'Pz'}, ...
        '{"TaskName":"rest","SamplingFrequency":100}', ...
        [header 'C3\tEEG\tuV\tn/a\tgood\nC4\tEEG\tuV\tn/a\tbad\nPz\tEEG\tuV\tn/a\tgood\n'], ...
        {'' '' ''}, {'good' 'bad' 'good'}, {}, [], {}, 'common');

    % 12, pop_importbids with bidschanloc off preserves existing dataset ref and status across lookup
    existing3 = struct('labels', {'C3' 'C4' 'Pz'}, 'ref', {'Fz' 'Fz' 'Fz'}, 'status', {'good' 'bad' 'good'});
    checkBidsImport(fullfile(folder, 'bids_off'), {'C3' 'C4' 'Pz'}, ...
        '{"TaskName":"rest","SamplingFrequency":100}', ...
        [header 'C3\tEEG\tuV\tCz\tgood\nC4\tEEG\tuV\tCz\tgood\nPz\tEEG\tuV\tCz\tgood\n'], ...
        {'Fz' 'Fz' 'Fz'}, {'good' 'bad' 'good'}, {}, existing3, {'bidschanloc', 'off'}, 'Fz');

    % 13 to 18, electrodes.tsv without channels.tsv
    A = eeg_emptyset;
    A.nbchan = 2;
    A.srate = 100;
    A.pnts = 100;
    A.trials = 1;
    A.data = single([1; 2]*ones(1, 100));
    A.xmin = 0;
    A.xmax = 0.99;
    A.chanlocs = struct('labels', {'C0' 'C1'});
    A = eeg_checkset(A);
    header = 'name\tx\ty\tz\n';
    c0 = 'C0\t-32\t77\t19\n';
    c1 = 'C1\t32\t74\t15\n';
    extra = 'ZZ\t1\t2\t88\n';
    both = {-32 77 19; 32 74 15};
    onlyC1 = {[] [] []; 32 74 15};
    rows = {[c1 c0], c1, [c0 c1 extra], [extra c0 c1]};
    expected = {both, onlyC1, both, both};
    for k = 1:4
        writeText(elecFile, [header rows{k}]);
        B = bids_importchanlocs(A, '', elecFile);
        checkPositions(B, A.data, {'C0' 'C1'}, expected{k});
    end

    % Aligned names that differ only in case keep the recording's spelling.
    writeText(elecFile, [header lower(c0) lower(c1)]);
    B = bids_importchanlocs(A, '', elecFile);
    checkPositions(B, A.data, {'C0' 'C1'}, both);

    % 17, the extra EGI reference is not a data channel
    egi = A;
    [egi.chanlocs.labels] = deal('E1', 'E2');
    writeText(elecFile, [header 'E1\t-32\t77\t19\nE2\t32\t74\t15\nCz\t1\t2\t88\n']);
    B = bids_importchanlocs(egi, '', elecFile);
    checkPositions(B, A.data, {'E1' 'E2'}, both);
    assert(isequal({B.chaninfo.nodatchans.labels}, {'Cz'}), 'Expected Cz as the EGI reference');

    % 18, no name in common: keep the positional assignment
    writeText(elecFile, [header 'A\t-32\t77\t19\nB\t32\t74\t15\n']);
    B = bids_importchanlocs(A, '', elecFile);
    checkPositions(B, A.data, {'A' 'B'}, both);

    unnamed = A;
    unnamed.chanlocs = struct('type', {'EEG' 'EEG'});
    B = bids_importchanlocs(unnamed, '', elecFile);
    checkPositions(B, A.data, {'A' 'B'}, both);

    % 19, import the reversed, shorter and longer files through pop_importbids
    for k = 1:3
        root = fullfile(folder, sprintf('bids_elec%d', k));
        B = importElectrodesOnly(root, A, [header rows{k}]);
        checkPositions(B, A.data, {'C0' 'C1'}, expected{k});
    end

    % 20 to 26, reserve exact spellings regardless of row order or channels.tsv.
    c1 = 'C1\t32\t77\t19\n';
    variant = 'c0\t0\t0\t100\n';
    both = {-32 77 19; 32 77 19};
    first = [c0 c1 variant];
    last = [variant c1 c0];
    writeText(channelFile, 'name\ttype\tunits\nC0\tEEG\tuV\nC1\tEEG\tuV\n');
    cases = {
        {'C0' 'C1'}, '',          first,                  both
        {'C0' 'C1'}, '',          last,                   both
        {'C0' 'C1'}, '',          lower([c1 c0]),         both
        {'C0' 'c0'}, '',          [variant c0],           {-32 77 19; 0 0 100}
        {'C0' 'C1'}, channelFile, first,                  both
        {'C0' 'C1'}, channelFile, last,                   both
        {'Fz' 'Cz'}, '',          'Fz\t-32\t77\t19\ncz\t0\t0\t100\nCz\t32\t77\t19\n', both
    };
    for k = 1:size(cases, 1)
        recording = A;
        recording.chanlocs = struct('labels', cases{k,1});
        writeText(elecFile, [header cases{k,3}]);
        B = bids_importchanlocs(recording, cases{k,2}, elecFile);
        checkPositions(B, A.data, cases{k,1}, cases{k,4});
    end

    % 27, the exact row also determines the angles for CTF coordinates in mm.
    root = fullfile(folder, 'bids_case');
    B = importElectrodesOnly(root, A, [header first], ...
        '{"EEGCoordinateSystem":"CTF","EEGCoordinateUnits":"mm"}');
    checkPositions(B, A.data, {'C0' 'C1'}, both);
    expected = convertlocs(struct('X', both(:,1)', 'Y', both(:,2)', 'Z', both(:,3)'), 'cart2topo');
    assert(all(abs([B.chanlocs.theta] - [expected.theta]) < 1e-9));
    assert(all(abs([B.chanlocs.radius] - [expected.radius]) < 1e-9));
    disp('test_bids_importchanlocs: 27 cases passed');
end

function checkPositions(B, data, labels, xyz)
    assert(isequal({B.chanlocs.labels}, labels), 'Unexpected channel labels: %s', strjoin({B.chanlocs.labels}, ', '));
    actual = [{B.chanlocs.X}; {B.chanlocs.Y}; {B.chanlocs.Z}]';
    assert(isequal(cellfun(@isempty, actual), cellfun(@isempty, xyz)), 'Unexpected missing coordinates');
    assert(all(abs([actual{:}] - [xyz{:}]) < 1e-9), 'Unexpected electrode positions');
    assert(isequal(B.data, data), 'Channel data changed');
end

function B = importElectrodesOnly(root, A, electrodes, coordsystem)
    eegDir = fullfile(root, 'sub-01', 'eeg');
    mkdir(eegDir);
    writeText(fullfile(root, 'dataset_description.json'), '{"Name":"test","BIDSVersion":"1.9.0"}');
    writeText(fullfile(eegDir, 'sub-01_task-rest_eeg.json'), '{"TaskName":"rest","SamplingFrequency":100}');
    writeText(fullfile(eegDir, 'sub-01_task-rest_electrodes.tsv'), electrodes);
    evalc('pop_saveset(A, ''filename'', ''sub-01_task-rest_eeg.set'', ''filepath'', eegDir);');
    args = {};
    if nargin > 3
        writeText(fullfile(eegDir, 'sub-01_task-rest_coordsystem.json'), coordsystem);
        args = {'bidschanloc', 'on', 'bidsevent', 'off', 'bidscoord', 'off'};
    end
    evalc('[~, ALLEEG] = pop_importbids(root, ''outputdir'', fullfile(root, ''out''), args{:});');
    B = eeg_checkset(ALLEEG(1), 'loaddata');
end

function checkImport(channelFile, elecFile, contents, chanlocs, expectedRef, expectedStatus)
    fid = fopen(channelFile, 'wt');
    fprintf(fid, contents);
    fclose(fid);
    A = eeg_emptyset;
    A.nbchan = 2;
    if ~isempty(chanlocs)
        A.chanlocs = chanlocs;
    end
    B = bids_importchanlocs(A, channelFile, elecFile);
    ref = {B.chanlocs.ref};
    ref(cellfun(@isempty, ref)) = {''};
    assert(isequal(ref, expectedRef), 'Expected references %s, got %s', ...
        strjoin(expectedRef, ', '), strjoin(cellfun(@char, ref, 'UniformOutput', false), ', '));
    assert(isequal({B.chanlocs.status}, expectedStatus), 'Expected statuses %s, got %s', ...
        strjoin(expectedStatus, ', '), strjoin({B.chanlocs.status}, ', '));
end

function checkBidsImport(root, labels, eegJson, channelsTsv, expectedRef, expectedStatus, expectedDesc, initChanlocs, extraArgs, expectedEegRef)
    if nargin < 8, initChanlocs = []; end
    if nargin < 9, extraArgs = {}; end
    if nargin < 10, expectedEegRef = expectedRef{1}; end
    eegDir = fullfile(root, 'sub-01', 'eeg');
    outDir = fullfile(root, 'out');
    mkdir(eegDir);
    writeText(fullfile(root, 'dataset_description.json'), '{"Name":"test","BIDSVersion":"1.9.0"}');
    writeText(fullfile(eegDir, 'sub-01_task-rest_eeg.json'), eegJson);
    writeText(fullfile(eegDir, 'sub-01_task-rest_channels.tsv'), channelsTsv);
    A = eeg_emptyset;
    A.nbchan = numel(labels);
    A.srate  = 100;
    A.pnts   = 10;
    A.trials = 1;
    A.data   = zeros(A.nbchan, A.pnts, 'single');
    A.xmin   = 0;
    A.xmax   = (A.pnts - 1) / A.srate;
    if ~isempty(initChanlocs)
        A.chanlocs = initChanlocs;
    end
    if ~exist('standard_1005.elc', 'file')
        addpath(fullfile(fileparts(which('dipfitdefs.m')), 'standard_BEM', 'elec'));
    end
    evalc('pop_saveset(A, ''filename'', ''sub-01_task-rest_eeg.set'', ''filepath'', eegDir);');
    evalc('[~, ALLEEG] = pop_importbids(root, ''outputdir'', outDir, extraArgs{:});');
    B = ALLEEG(1);
    assert(all(~cellfun(@isempty, {B.chanlocs.theta})), 'Expected looked-up coordinates');
    gotRef = {B.chanlocs.ref};
    gotRef(cellfun(@isempty, gotRef)) = {''};
    assert(isequal(gotRef, expectedRef), 'Unexpected chanlocs.ref after pop_importbids');
    assert(isequal({B.chanlocs.status}, expectedStatus), 'Unexpected chanlocs.status after pop_importbids');
    if ~isempty(expectedDesc)
        assert(isequal({B.chanlocs.status_description}, expectedDesc), 'Unexpected status_description after pop_importbids');
    end
    assert(strcmp(B.ref, expectedEegRef), 'Expected EEG.ref %s, got %s', expectedEegRef, char(B.ref));
end

function writeText(file, contents)
    fid = fopen(file, 'wt');
    fprintf(fid, contents);
    fclose(fid);
end
