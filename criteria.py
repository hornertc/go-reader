"""Species flags for the offline reference. Local availability is user-configured."""
REGIONAL={83,115,122,128,214,222,313,314,324,335,336,337,338,357,369,417,441,455,422,423,439,480,481,482,511,512,514,513,515,516,539,538,550,556,561,626,631,632,707,741,676,764,669,670,671,701,794,795,796,797,798,664,665,666,805,806,874,978,931,774,865,864,866}
BEAST=set(range(793,800))|{803,804,805,806}

def special_tags(d):
    n = int(d['id'])
    return [tag for tag, enabled in [
        ('Ultra Beast', n in BEAST),
        ('Mythical', d['is_mythical']=='1'),
        ('Legendary', d['is_legendary']=='1'),
    ] if enabled]
