<?php

/*
| Fixed asset code format: {prefix}-{branch}-{sub category}-{number}, e.g. MOU-BHA-OFT-10.
| The branch abbreviations are the ones used in the opening register (FixedAssets.xls).
*/
return [
    'prefix' => 'MOU',

    // Registers that share one running number with the main prefix.
    'shared_prefixes' => ['MOU', 'COAST'],

    // branch_code => abbreviation. A branch missing here gets one derived from its name.
    'branches' => [
        '0000' => 'H/O',
        '0001' => 'NAO',
        '0002' => 'ATR',
        '0003' => 'RAN',
        '0004' => 'BHA',
        '0005' => 'BAN',
        '0006' => 'KIR',
        '0007' => 'ABA',
        '0008' => 'HAP',
        '0009' => 'BAD',
        '0010' => 'SAH',
        '0011' => 'ADA',
        '0012' => 'SHA',
        '0013' => 'BET',
        '0014' => 'TIL',
        '0015' => 'SAN',
        '0016' => 'CHE',
        '0017' => 'NAZ',
        '0018' => 'MOH',
        '0019' => 'PAH',
        '0020' => 'CHA',
        '0021' => 'SAP',
        '0022' => 'CHO',
        '0023' => 'FAT',
        '0024' => 'SHI',
        '0025' => 'GAN',
        '0026' => 'KAT',
        '0027' => 'HAT',
        '0028' => 'KHA',
        '0029' => 'SIB',
        '0030' => 'DIG',
        '0031' => 'NAL',
        '0032' => 'SAM',
        '0033' => 'RAJ',
        '0034' => 'AGR',
        '0035' => 'DOR',
        '0036' => 'NAC',
        '0037' => 'AKK',
        '0038' => 'KHE',
        '0039' => 'CHP',
        '0040' => 'KIC',
        '0041' => 'RJB',
        '0042' => 'KHL',
        // Not in the opening register; chosen so they do not clash with the ones above.
        '0043' => 'RBH',
        '0044' => 'SWA',
        '0045' => 'PRA',
        '0046' => 'KAN',
    ],

    // Sub category codes the register writes in a different case.
    'sub_category_labels' => [
        'MCH' => 'MCh',
    ],
];
