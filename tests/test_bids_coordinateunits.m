function test_bids_coordinateunits
    folder = tempname;
    mkdir(folder);
    cleanup = onCleanup(@() rmdir(folder, 's'));
    sample = pop_loadset('filename', 'eeglab_data.set', ...
        'filepath', fullfile(fileparts(which('eeglab')), 'sample_data'));
    data = sample.data(1:2, 1:100);
    xyz = [77 32 19; 77 -32 19];
    units = {'m', 'cm', 'mm'};
    factors = [1000 10 1];
    for existing = [false true]
        for k = 1:3
            root = tempname(folder);
            raw = xyz / factors(k);
            prefix = makeDataset(root, data, existing, raw, units{k});
            [E, B] = readDataset(root);
            checkPositions(E, xyz);
            assert(isequal(E.data, data) && isequal({E.chanlocs.unit}, {'uV' 'uV'}));
            assert(strcmp(E.chaninfo.unit, 'mm') && strcmp(E.chaninfo.BIDS.EEGCoordinateUnits, 'mm'));
            assert(strcmp(B.coordsystem.EEGCoordinateUnits, units{k}));
            assert(isequal(cell2mat(B.data.elecinfo(2:3, 2:4)), raw));

            % Read the written files independently, then import the new copy.
            copy = tempname(folder);
            copyfile(root, copy);
            dest = strrep(prefix, root, copy);
            bids_writeelectrodefile(E, dest, 'export', 'on');
            coords = jsondecode(fileread([dest '_coordsystem.json']));
            assert(strcmp(coords.EEGCoordinateUnits, 'mm'));
            rows = bids_loadfile([dest '_electrodes.tsv']);
            assert(isequal(cell2mat(rows(2:3, 2:4)), xyz));
            checkPositions(readDataset(copy), xyz);
        end
    end
    % CapTrak axes and cm must both be converted exactly once.
    root = tempname(folder);
    cap = [-xyz(:,2) xyz(:,1) xyz(:,3)];
    prefix = makeDataset(root, data, true, cap/10, 'cm');
    sidecar = [prefix '_coordsystem.json'];
    writeText(sidecar, '{"EEGCoordinateSystem":"CapTrak","EEGCoordinateUnits":"cm"}');
    E = readDataset(root);
    checkPositions(E, xyz);
    [other, ~, ~, index] = bids_importchanlocs(E, '', [prefix '_electrodes.tsv'], {sidecar}, 'ieeg');
    assert(isempty(index) && max(abs([other.chanlocs.X] - 7.7)) < 1e-6);
    bids_writeelectrodefile(E, prefix, 'export', 'on');
    rows = bids_loadfile([prefix '_electrodes.tsv']);
    assert(isequal(cell2mat(rows(2:3, 2:4)), cap));
    checkPositions(readDataset(root), xyz);

    % Without a known scale, CapTrak still needs aligned rows for the axis swap.
    % With only two electrodes, a single Z would expand to both rows.
    root = tempname(folder);
    prefix = makeDataset(root, sample.data(1:3, 1:100), false, [cap/10; 2 5 3], 'n/a');
    writeText([prefix '_coordsystem.json'], '{"EEGCoordinateSystem":"CapTrak"}');
    writeText([prefix '_electrodes.tsv'], 'name\tx\ty\tz\nC0\t-3.2\t7.7\t1.9\nC1\t3.2\t7.7\t\nC2\t2\t5\t3\n');
    E = readDataset(root);
    assert(isequal([E.chanlocs.X], [7.7 7.7 5]) && isequal([E.chanlocs.Y], [3.2 -3.2 -2]));
    assert(isequal({E.chanlocs.Z}, {1.9 [] 3}) && isempty(E.chanlocs(2).sph_radius));
    assert(~isfield(E.chaninfo, 'unit') || isempty(E.chaninfo.unit));
    writeText([prefix '_coordsystem.json'], '{"EEGCoordinateSystem":"CapTrak","EEGCoordinateUnits":"n/a"}');
    writeText([prefix '_electrodes.tsv'], 'name\tx\ty\tz\nC0\t-3.2\t7.7\t\nC1\t3.2\t7.7\t\nC2\t2\t5\t\n');
    E = readDataset(root);
    assert(isequal([E.chanlocs.X], [7.7 7.7 5]) && isequal([E.chanlocs.Y], [3.2 -3.2 -2]));
    assert(all(cellfun(@isempty, {E.chanlocs.Z})));

    % An inherited unit applies even when landmark import is disabled.
    root = tempname(folder);
    prefix = makeDataset(root, data, true, xyz/10, 'cm');
    sidecar = [prefix '_coordsystem.json'];
    electrodes = [prefix '_electrodes.tsv'];
    movefile(sidecar, fullfile(root, 'sub-01', 'sub-01_coordsystem.json'));
    writeText(sidecar, ['{"AnatomicalLandmarkCoordinates":{"NAS":[9,0,0]},' ...
                        '"AnatomicalLandmarkCoordinateUnits":"cm"}']);
    E = readDataset(root);
    checkPositions(E, xyz);
    assert(abs(E.chaninfo.nodatchans(1).X - 90) < 1e-6);
    E = readDataset(root, 'bidscoord', 'off');
    checkPositions(E, xyz);
    assert(strcmp(E.chaninfo.unit, 'mm') && ~isfield(E.chaninfo, 'BIDS'));
    E = readDataset(root, 'bidschanloc', 'off');
    assert(all(abs([E.chanlocs.X] - 30) < 1e-6) && strcmp(E.chaninfo.BIDS.EEGCoordinateUnits, 'cm'));

    % Unknown and unspecified landmark units leave the landmark unchanged.
    for unit = {'millimeters', 'n/a'}
        writeText(sidecar, ['{"AnatomicalLandmarkCoordinates":{"NAS":[9,0,0]},' ...
                            '"AnatomicalLandmarkCoordinateUnits":"%s"}'], unit{1});
        E = readDataset(root);
        checkPositions(E, xyz);
        assert(abs(E.chaninfo.nodatchans(1).X - 9) < 1e-6);
    end

    % Match labels, leave unmatched positions alone, and allow electrodes alone.
    writeText(electrodes, 'name\tx\ty\tz\nC1\t7.7\t-3.2\t1.9\nC0\t7.7\t3.2\t1.9\n');
    checkPositions(readDataset(root), xyz);
    writeText(electrodes, 'name\tx\ty\tz\nC1\t7.7\t-3.2\t1.9\n');
    E = readDataset(root);
    assert(max(abs([E.chanlocs.X] - [30 77])) < 1e-6);
    assert(max(abs([E.chanlocs.sph_radius] - [50 sqrt(7314)])) < 1e-6);
    writeText(electrodes, 'name\tx\ty\tz\nC0\t7.7\t3.2\t1.9\nC1\t7.7\t-3.2\t1.9\n');
    delete([prefix '_task-rest_channels.tsv']);
    checkPositions(readDataset(root), xyz);

    % Only the matching space changes in export metadata.
    root = tempname(folder);
    prefix = makeDataset(root, data, true, xyz/1000, 'm');
    sidecar = [prefix '_coordsystem.json'];
    movefile([prefix '_electrodes.tsv'], [prefix '_space-B_electrodes.tsv']);
    movefile(sidecar, [prefix '_space-B_coordsystem.json']);
    writeText([prefix '_space-A_coordsystem.json'], '{"EEGCoordinateUnits":"cm"}');
    [E, B] = readDataset(root);
    checkPositions(E, xyz);
    assert(strcmp(E.chaninfo.BIDS.coordsystems{1}.EEGCoordinateUnits, 'cm'));
    assert(strcmp(E.chaninfo.BIDS.coordsystems{2}.EEGCoordinateUnits, 'mm'));
    assert(strcmp(B.coordsystems{2}.EEGCoordinateUnits, 'm'));

    % XY is in mm even when no electrode has a usable Z or spherical radius.
    root = tempname(folder);
    prefix = makeDataset(root, data, true, xyz/10, 'cm');
    electrodes = [prefix '_electrodes.tsv'];
    writeText(electrodes, 'name\tx\ty\tz\nC0\t7.7\t3.2\tn/a\nC1\t7.7\t-3.2\tn/a\n');
    [E, B] = readDataset(root);
    assert(strcmp(E.chaninfo.unit, 'mm') && strcmp(B.coordsystem.EEGCoordinateUnits, 'cm'));
    dest = tempname(folder);
    bids_writeelectrodefile(E, dest, 'export', 'on');
    coords = jsondecode(fileread([dest '_coordsystem.json']));
    rows = bids_loadfile([dest '_electrodes.tsv']);
    assert(strcmp(coords.EEGCoordinateUnits, 'mm') && isequal(cell2mat(rows(2:3, 2:3)), xyz(:,1:2)));

    % A blank Z must not leave that row in cm or reuse its old radius.
    writeText(electrodes, 'name\tx\ty\tz\nC0\t7.7\t3.2\t1.9\nC1\t7.7\t-3.2\t\n');
    E = readDataset(root);
    assert(isequal([[E.chanlocs.X]' [E.chanlocs.Y]'], xyz(:,1:2)));
    assert(E.chanlocs(1).Z == 19 && isempty(E.chanlocs(2).Z));
    assert(isempty(E.chanlocs(2).sph_radius) && strcmp(E.chaninfo.BIDS.EEGCoordinateUnits, 'mm'));

    % Neither row has an angle. Channel lookup must not replace the measured axes.
    writeText(electrodes, 'name\tx\ty\tz\nC0\t\t3.2\t1.9\nC1\t7.7\t\t1.9\n');
    E = readDataset(root);
    assert(isempty(E.chanlocs(1).X) && E.chanlocs(1).Y == 32);
    assert(E.chanlocs(2).X == 77 && isempty(E.chanlocs(2).Y));
    assert(isequal([E.chanlocs.Z], [19 19]));

    % Missing positions stay missing. Discarded rows cannot set the unit.
    root = tempname(folder);
    prefix = makeDataset(root, data, true, xyz/10, 'cm');
    electrodes = [prefix '_electrodes.tsv'];
    sidecar = [prefix '_coordsystem.json'];
    channels = [prefix '_task-rest_channels.tsv'];
    writeText(electrodes, 'name\tx\ty\tz\nC0\t7.7\t3.2\t1.9\nC1\tn/a\tn/a\tn/a\n');
    [E, B] = readDataset(root);
    assert(all(isnan(cell2mat(B.data.elecinfo(3, 2:4)))));
    assert(abs(E.chanlocs(1).X - 77) < 1e-6 && isempty(E.chanlocs(2).X));
    assert(isempty(E.chanlocs(2).sph_radius));
    other = [prefix '_acq-other_coordsystem.json'];
    writeText(other, '{"EEGCoordinateUnits":"m"}');
    [ambiguous, ~, ~, index] = bids_importchanlocs(E, channels, electrodes, {sidecar, other});
    assert(isempty(index) && abs(ambiguous.chanlocs(1).X - 7.7) < 1e-6);
    writeText(channels, 'name\ttype\tunits\nC0\tEEG\tuV\nC1\tEEG\tuV\nC2\tEEG\tuV\n');
    [kept, ~, ~, index] = bids_importchanlocs(E, channels, electrodes, {sidecar});
    assert(isempty(index) && isequaln(kept.chanlocs, E.chanlocs));

    % No declared scale: never infer one from the magnitude.
    root = tempname(folder);
    prefix = makeDataset(root, data, false, xyz/10, 'n/a');
    sidecar = [prefix '_coordsystem.json'];
    for contents = {'{"EEGCoordinateUnits":"n/a"}', '{"EEGCoordinateUnits":"ft"}', '{"EEGCoordinateSystem":"EEGLAB"}', ''}
        if isempty(contents{1}), delete(sidecar); else, writeText(sidecar, contents{1}); end
        E = readDataset(root);
        assert(max(abs([E.chanlocs.X] - 7.7)) < 1e-6);
        assert(~isfield(E.chaninfo, 'unit') || isempty(E.chaninfo.unit));
    end
    disp('test_bids_coordinateunits passed');
end

function checkPositions(E, xyz)
    locs = E.chanlocs;
    assert(isequal({locs.labels}, {'C0' 'C1'}));
    actual = [[locs.X]' [locs.Y]' [locs.Z]'];
    assert(max(abs(actual(:) - xyz(:))) < 1e-6, 'Unexpected positions %s', mat2str(actual));
    assert(isequal(size(actual), [2 3]) && numel([locs.sph_radius]) == 2);
    assert(all(abs([locs.sph_radius] - sqrt(7314)) < 1e-6));
    assert(abs(locs(1).theta + 22.567009) < 1e-6);
end

function [E, B] = readDataset(root, varargin)
    out = tempname(fileparts(root));
    evalc('[~, A, B] = pop_importbids(root, ''outputdir'', out, ''studyName'', ''s'', ''bidsevent'', ''off'', varargin{:});');
    E = eeg_checkset(A(1));
end

function prefix = makeDataset(root, data, existing, raw, unit)
    folder = fullfile(root, 'sub-01', 'eeg');
    mkdir(folder);
    prefix = fullfile(folder, 'sub-01');
    writeText(fullfile(root, 'dataset_description.json'), '{"Name":"test","BIDSVersion":"1.9.0"}');
    writeText([prefix '_task-rest_eeg.json'], '{"TaskName":"rest","SamplingFrequency":100}');
    ids = 0:size(data,1)-1;
    writeText([prefix '_task-rest_channels.tsv'], 'name\ttype\tunits\n%s', sprintf('C%d\tEEG\tuV\n', ids));
    writeText([prefix '_electrodes.tsv'], 'name\tx\ty\tz\n%s', sprintf('C%d\t%g\t%g\t%g\n', [ids; raw']));
    writeText([prefix '_coordsystem.json'], '{"EEGCoordinateSystem":"EEGLAB","EEGCoordinateUnits":"%s"}', unit);
    A = eeg_emptyset;
    A.data = data;
    [A.nbchan, A.pnts] = size(data);
    A.srate = 100;
    A.trials = 1;
    A.xmax = (A.pnts-1)/A.srate;
    A.chanlocs = struct('labels', arrayfun(@(id) sprintf('C%d', id), ids, 'UniformOutput', false));
    if existing
        A.chanlocs = convertlocs(struct('labels', {'C0' 'C1'}, 'X', 30, 'Y', {40 -40}, 'Z', 0), 'cart2all');
    end
    A = eeg_checkset(A);
    evalc('pop_saveset(A, ''filename'', ''sub-01_task-rest_eeg.set'', ''filepath'', folder, ''savemode'', ''onefile'');');
end

function writeText(file, contents, varargin)
    fid = fopen(file, 'wt');
    fprintf(fid, contents, varargin{:});
    fclose(fid);
end
