function test_pop_importbids_task_electrodes
    folder = tempname;
    mkdir(folder);
    cleanup = onCleanup(@() rmdir(folder, 's'));
    root = fullfile(folder, 'bids');
    eegDir = fullfile(root, 'sub-01', 'ses-pre', 'eeg');
    mkdir(eegDir);
    session = fullfile(eegDir, 'sub-01_ses-pre');
    base = [session '_task-rest_run-01'];
    writeText(fullfile(root, 'dataset_description.json'), '{"Name":"test","BIDSVersion":"1.9.0"}');
    writeText(fullfile(root, 'participants.tsv'), 'participant_id\nsub-01\n');
    writeText([session '_coordsystem.json'], '{"EEGCoordinateSystem":"CTF","EEGCoordinateUnits":"mm"}');
    writeText([base '_eeg.json'], '{"TaskName":"rest","SamplingFrequency":100}');
    writeText([base '_channels.tsv'], 'name\ttype\tunits\nFz\tEEG\tuV\nCz\tEEG\tuV\n');
    shared = [session '_electrodes.tsv'];
    header = 'name\tx\ty\tz\n';
    writeText(shared, [header 'Fz\t10\t20\t30\nCz\t40\t50\t60\n']);

    sample = pop_loadset('filename', 'eeglab_data.set', ...
        'filepath', fullfile(fileparts(which('eeglab')), 'sample_data'));
    EEG = eeg_emptyset;
    EEG.nbchan = 2;
    EEG.srate = 100;
    EEG.pnts = 100;
    EEG.trials = 1;
    EEG.xmax = (EEG.pnts - 1) / EEG.srate;
    EEG.data = sample.data(1:2, 1:100);
    EEG.event = struct('type', 'stim', 'latency', 25);
    EEG.chanlocs = struct('labels', {'Fz' 'Cz'}, 'X', {1 4}, 'Y', {2 5}, 'Z', {3 6});
    EEG.chanlocs = convertlocs(EEG.chanlocs, 'cart2all');
    EEG = eeg_checkset(EEG);
    pop_saveset(EEG, 'filename', [base '_eeg.set']);

    original = [1 2 3; 4 5 6];
    tableXYZ = [10 20 30; 40 50 60];
    checkImport('off', original);
    checkImport('off', original, 'bidstask', 'rest');
    checkImport('on', tableXYZ);
    checkImport('on', tableXYZ, 'bidstask', 'rest');
    checkImport('on', tableXYZ, 'bidstask', {'motor' 'rest'});

    motor = [session '_task-motor_electrodes.tsv'];
    movefile(shared, motor);
    checkImport('on', original, 'bidstask', 'rest');
    checkImport('on', original, 'bidstask', {'motor' 'rest'});
    prefix = [session '_task-resting_electrodes.tsv'];
    movefile(motor, prefix);
    checkImport('on', original, 'bidstask', 'rest');
    movefile(prefix, shared);
    writeText([session '_task-rest_electrodes.tsv'], [header 'Fz\t10\t20\t31\nCz\t40\t50\t61\n']);
    checkImport('on', [10 20 31; 40 50 61], 'bidstask', 'rest');
    writeText([base '_electrodes.tsv'], [header 'Fz\t10\t20\t32\nCz\t40\t50\t62\n']);
    checkImport('on', [10 20 32; 40 50 62], 'bidstask', 'rest');
    disp('test_pop_importbids_task_electrodes: 10 cases passed');

    function checkImport(locations, expected, varargin)
        [~, A] = pop_importbids(root, 'subjects', 1, 'bidsevent', 'off', ...
            'bidschanloc', locations, 'outputdir', tempname(folder), varargin{:});
        assert(numel(A) == 1 && strcmp(A.BIDS.sourcefile, [base '_eeg.set']));
        assert(isequal(eeg_getdatact(A), EEG.data));
        assert(isequal({A.chanlocs.labels}, {'Fz' 'Cz'}));
        assert(numel(A.event) == 1 && strcmp(A.event.type, 'stim') && A.event.latency == 25);
        xyz = [[A.chanlocs.X]' [A.chanlocs.Y]' [A.chanlocs.Z]'];
        assert(isequal(size(xyz), size(expected)) && all(abs(xyz(:) - expected(:)) < 1e-9), ...
            'Expected XYZ %s mm, got %s mm', mat2str(expected), mat2str(xyz));
    end
end

function writeText(file, contents)
    fid = fopen(file, 'wt');
    fprintf(fid, contents);
    fclose(fid);
end
