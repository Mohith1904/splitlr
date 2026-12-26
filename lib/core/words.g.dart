// Made by tool/words/build.py from the lists next to it. Don't edit.
// ignore_for_file: lines_longer_than_80_chars

/// Each category with its pictures.
const catalogText = '''
food dinner curry noodles pot paella rice takeout bento pizza burger fries sandwich roll taco wrap hotdog spaghetti sushi dumpling falafel salad drumstick steak prawns crab skewers breakfast eggs waffle croissant flatbread pretzel bagel tea teapot coffee boba juice soda coconutwater drinks beer cheers wine cocktail whisky champagne icecream softice gola cakeslice cupcake pie donut cookie chocolate candy lollipop custard
groceries groceries basket greens broccoli carrot tomato onion potato garlic eggplant corn chilli capsicum cucumber mushroom beans nuts coconut banana apple mango grapes watermelon orange lemon pineapple strawberry avocado milk egg bread cheese butter honey salt jar grain meat fish shrimp soap sponge tissue lotion store canned
transport cab auto car suv bus minibus busstop train metro tram locomotive flight takeoff helicopter bike motorbike bicycle kick petrol charging road parking ferry speedboat sailboat ship canoe truck wheel boarding
stay hotel stay bell key trip cottage hut tent camp beach island mountain castle sunrise
home rent flat sofa chair plant clean bucket plunger toilet bath shower mirror window door repair hammer wrench screwdriver toolbox ladder brick paint bin frame clock candle coldbox extinguisher
bills power bolt plug battery water tap gas wifi signal internet phone telephone tv calendar insurance cover ac bill
shopping shopping package mall tag tshirt shirt dress kurta sari jeans shorts coat shoes boots sandals heels slippers socks cap hat scarf handbag purse backpack laptop desktop keyboard mouse headphones watch camera glasses sunglasses lipstick ring gem umbrella torch thread yarn radio disc
fun ticket movie clapper music mic guitar drum piano videogame joystick bowling cricket game badminton tennis basketball volleyball pingpong pool darts golf boxing skates skis skateboard kite trek ferris coaster circus museum stadium fishing diving swim surf cards dice chess casino club party confetti fireworks trophy art theatre puzzle map elephant tiger camel horse paraglide cablecar snowman
health health doctor hospital ambulance dentist injection bandage thermometer blood eye xray lab heart crutch gym yoga haircut scissors razor comb toothbrush herb
gifts gift cake balloon bouquet rose flowers ribbon shagun card chocolates diya temple mosque church wedding pray beads xmas lantern donation
education books book notebook pencil pen school degree abacus folder clipboard print office briefcase news science globe chart
family pet dog cat rabbit aquarium bird baby babybottle pram teddy carousel crayon
money fees cash spent coin bank creditcard law idcard passport exchange post
other other memo pin star sparkles smoke alarm paid lock''';

/// Sets of pictures: name, category, pictures.
const mixesText = '''
meal food dinner curry noodles pot paella bento takeout rice salad
snack food fries dumpling sandwich roll burger pizza taco pretzel falafel
morning food breakfast eggs croissant waffle flatbread
sweet food icecream donut cakeslice cupcake custard softice cookie candy
sip food drinks soda juice boba coconutwater
hot food tea coffee teapot
booze food cheers beer cocktail wine whisky
groceries groceries groceries basket store greens tomato milk bread carrot
veg groceries greens carrot tomato broccoli onion potato capsicum eggplant
fruit groceries apple banana mango grapes watermelon orange pineapple
ride transport cab auto car bike
travel stay trip map beach mountain takeoff sunrise
stay stay stay hotel key bell cottage
house home rent flat sofa plant key door
fix home repair toolbox wrench screwdriver hammer
utility bills calendar power bill
clothes shopping tshirt dress shirt jeans kurta coat
shop shopping shopping package tag mall
gadget shopping laptop headphones keyboard camera watch
fun fun ticket ferris confetti map clapper
sport fun game cricket badminton basketball tennis trophy
party fun party confetti club balloon cheers
medical health health doctor thermometer bandage
beauty health scissors haircut comb razor
gift gifts gift ribbon bouquet chocolates balloon
festival gifts diya lantern flowers temple
study education books notebook pencil school abacus
work education briefcase office folder chart
kids family teddy carousel crayon babybottle
pets family pet dog cat
fee money fees bank coin creditcard
any other other''';

/// Emoji people type, and the picture or mix that shows the same.
const emojiPictures = {
  '🍽': 'dinner',
  '🍛': 'curry',
  '🍜': 'noodles',
  '🍲': 'pot',
  '🥘': 'paella',
  '🍚': 'rice',
  '🥡': 'takeout',
  '🍱': 'bento',
  '🍕': 'pizza',
  '🍔': 'burger',
  '🍟': 'fries',
  '🥪': 'sandwich',
  '🌯': 'roll',
  '🌮': 'taco',
  '🥙': 'wrap',
  '🌭': 'hotdog',
  '🍝': 'spaghetti',
  '🍣': 'sushi',
  '🥟': 'dumpling',
  '🧆': 'falafel',
  '🥗': 'salad',
  '🍗': 'drumstick',
  '🥩': 'steak',
  '🍤': 'prawns',
  '🦀': 'crab',
  '🍢': 'skewers',
  '🥞': 'breakfast',
  '🍳': 'eggs',
  '🧇': 'waffle',
  '🥐': 'croissant',
  '🫓': 'flatbread',
  '🥨': 'pretzel',
  '🥯': 'bagel',
  '🍵': 'tea',
  '🫖': 'teapot',
  '☕': 'coffee',
  '🧋': 'boba',
  '🧃': 'juice',
  '🥤': 'soda',
  '🧉': 'coconutwater',
  '🍹': 'drinks',
  '🍺': 'beer',
  '🍻': 'cheers',
  '🍷': 'wine',
  '🍸': 'cocktail',
  '🥃': 'whisky',
  '🍾': 'champagne',
  '🍨': 'icecream',
  '🍦': 'softice',
  '🍧': 'gola',
  '🍰': 'cakeslice',
  '🧁': 'cupcake',
  '🥧': 'pie',
  '🍩': 'donut',
  '🍪': 'cookie',
  '🍫': 'chocolate',
  '🍬': 'candy',
  '🍭': 'lollipop',
  '🍮': 'custard',
  '🛒': 'groceries',
  '🧺': 'basket',
  '🥬': 'greens',
  '🥦': 'broccoli',
  '🥕': 'carrot',
  '🍅': 'tomato',
  '🧅': 'onion',
  '🥔': 'potato',
  '🧄': 'garlic',
  '🍆': 'eggplant',
  '🌽': 'corn',
  '🌶': 'chilli',
  '🫑': 'capsicum',
  '🥒': 'cucumber',
  '🍄': 'mushroom',
  '🫘': 'beans',
  '🥜': 'nuts',
  '🥥': 'coconut',
  '🍌': 'banana',
  '🍎': 'apple',
  '🥭': 'mango',
  '🍇': 'grapes',
  '🍉': 'watermelon',
  '🍊': 'orange',
  '🍋': 'lemon',
  '🍍': 'pineapple',
  '🍓': 'strawberry',
  '🥑': 'avocado',
  '🥛': 'milk',
  '🥚': 'egg',
  '🍞': 'bread',
  '🧀': 'cheese',
  '🧈': 'butter',
  '🍯': 'honey',
  '🧂': 'salt',
  '🫙': 'jar',
  '🌾': 'grain',
  '🍖': 'meat',
  '🐟': 'fish',
  '🦐': 'shrimp',
  '🧼': 'soap',
  '🧽': 'sponge',
  '🧻': 'tissue',
  '🧴': 'lotion',
  '🏪': 'store',
  '🥫': 'canned',
  '🚖': 'cab',
  '🛺': 'auto',
  '🚗': 'car',
  '🚙': 'suv',
  '🚌': 'bus',
  '🚐': 'minibus',
  '🚏': 'busstop',
  '🚄': 'train',
  '🚇': 'metro',
  '🚊': 'tram',
  '🚂': 'locomotive',
  '✈': 'flight',
  '🛫': 'takeoff',
  '🚁': 'helicopter',
  '🛵': 'bike',
  '🏍': 'motorbike',
  '🚲': 'bicycle',
  '🛴': 'kick',
  '⛽': 'petrol',
  '🔌': 'charging',
  '🛣': 'road',
  '🅿': 'parking',
  '⛴': 'ferry',
  '🚤': 'speedboat',
  '⛵': 'sailboat',
  '🛳': 'ship',
  '🛶': 'canoe',
  '🚚': 'truck',
  '🛞': 'wheel',
  '🎫': 'boarding',
  '🏨': 'hotel',
  '🛏': 'stay',
  '🛎': 'bell',
  '🔑': 'key',
  '🧳': 'trip',
  '🏡': 'cottage',
  '🛖': 'hut',
  '⛺': 'tent',
  '🏕': 'camp',
  '🏖': 'beach',
  '🏝': 'island',
  '🏔': 'mountain',
  '🏰': 'castle',
  '🌄': 'sunrise',
  '🏠': 'rent',
  '🏘': 'flat',
  '🛋': 'sofa',
  '🪑': 'chair',
  '🪴': 'plant',
  '🧹': 'clean',
  '🪣': 'bucket',
  '🪠': 'plunger',
  '🚽': 'toilet',
  '🛁': 'bath',
  '🚿': 'shower',
  '🪞': 'mirror',
  '🪟': 'window',
  '🚪': 'door',
  '🛠': 'repair',
  '🔨': 'hammer',
  '🔧': 'wrench',
  '🪛': 'screwdriver',
  '🧰': 'toolbox',
  '🪜': 'ladder',
  '🧱': 'brick',
  '🖌': 'paint',
  '🗑': 'bin',
  '🖼': 'frame',
  '🕰': 'clock',
  '🕯': 'candle',
  '🧊': 'coldbox',
  '🧯': 'extinguisher',
  '💡': 'power',
  '⚡': 'bolt',
  '🔋': 'battery',
  '💧': 'water',
  '🚰': 'tap',
  '🔥': 'gas',
  '📡': 'wifi',
  '📶': 'signal',
  '🌐': 'internet',
  '📱': 'phone',
  '☎': 'telephone',
  '📺': 'tv',
  '📅': 'calendar',
  '🛡': 'insurance',
  '☔': 'cover',
  '❄': 'ac',
  '🧾': 'bill',
  '🛍': 'shopping',
  '📦': 'package',
  '🏬': 'mall',
  '🏷': 'tag',
  '👕': 'tshirt',
  '👔': 'shirt',
  '👗': 'dress',
  '👚': 'kurta',
  '🥻': 'sari',
  '👖': 'jeans',
  '🩳': 'shorts',
  '🧥': 'coat',
  '👟': 'shoes',
  '👞': 'boots',
  '👡': 'sandals',
  '👠': 'heels',
  '🩴': 'slippers',
  '🧦': 'socks',
  '🧢': 'cap',
  '👒': 'hat',
  '🧣': 'scarf',
  '👜': 'handbag',
  '👛': 'purse',
  '🎒': 'backpack',
  '💻': 'laptop',
  '🖥': 'desktop',
  '⌨': 'keyboard',
  '🖱': 'mouse',
  '🎧': 'headphones',
  '⌚': 'watch',
  '📷': 'camera',
  '👓': 'glasses',
  '🕶': 'sunglasses',
  '💄': 'lipstick',
  '💍': 'ring',
  '💎': 'gem',
  '🌂': 'umbrella',
  '🔦': 'torch',
  '🧵': 'thread',
  '🧶': 'yarn',
  '📻': 'radio',
  '💿': 'disc',
  '🎟': 'ticket',
  '🍿': 'movie',
  '🎬': 'clapper',
  '🎶': 'music',
  '🎤': 'mic',
  '🎸': 'guitar',
  '🥁': 'drum',
  '🎹': 'piano',
  '🎮': 'videogame',
  '🕹': 'joystick',
  '🎳': 'bowling',
  '🏏': 'cricket',
  '⚽': 'game',
  '🏸': 'badminton',
  '🎾': 'tennis',
  '🏀': 'basketball',
  '🏐': 'volleyball',
  '🏓': 'pingpong',
  '🎱': 'pool',
  '🎯': 'darts',
  '⛳': 'golf',
  '🥊': 'boxing',
  '⛸': 'skates',
  '🎿': 'skis',
  '🛹': 'skateboard',
  '🪁': 'kite',
  '🥾': 'trek',
  '🎡': 'ferris',
  '🎢': 'coaster',
  '🎪': 'circus',
  '🏛': 'museum',
  '🏟': 'stadium',
  '🎣': 'fishing',
  '🤿': 'diving',
  '🥽': 'swim',
  '🌊': 'surf',
  '🃏': 'cards',
  '🎲': 'dice',
  '♟': 'chess',
  '🎰': 'casino',
  '🪩': 'club',
  '🎉': 'party',
  '🎊': 'confetti',
  '🎆': 'fireworks',
  '🏆': 'trophy',
  '🎨': 'art',
  '🎭': 'theatre',
  '🧩': 'puzzle',
  '🗺': 'map',
  '🐘': 'elephant',
  '🐅': 'tiger',
  '🐫': 'camel',
  '🐎': 'horse',
  '🪂': 'paraglide',
  '🚡': 'cablecar',
  '☃': 'snowman',
  '💊': 'health',
  '🩺': 'doctor',
  '🏥': 'hospital',
  '🚑': 'ambulance',
  '🦷': 'dentist',
  '💉': 'injection',
  '🩹': 'bandage',
  '🌡': 'thermometer',
  '🩸': 'blood',
  '👁': 'eye',
  '🩻': 'xray',
  '🧪': 'lab',
  '❤': 'heart',
  '🩼': 'crutch',
  '🏋': 'gym',
  '🪷': 'yoga',
  '💈': 'haircut',
  '✂': 'scissors',
  '🪒': 'razor',
  '🪮': 'comb',
  '🪥': 'toothbrush',
  '🌿': 'herb',
  '🎁': 'gift',
  '🎂': 'cake',
  '🎈': 'balloon',
  '💐': 'bouquet',
  '🌹': 'rose',
  '🌻': 'flowers',
  '🎀': 'ribbon',
  '🧧': 'shagun',
  '💌': 'card',
  '💝': 'chocolates',
  '🪔': 'diya',
  '🛕': 'temple',
  '🕌': 'mosque',
  '⛪': 'church',
  '💒': 'wedding',
  '🙏': 'pray',
  '📿': 'beads',
  '🎄': 'xmas',
  '🏮': 'lantern',
  '🎗': 'donation',
  '📚': 'books',
  '📖': 'book',
  '📔': 'notebook',
  '✏': 'pencil',
  '🖊': 'pen',
  '🏫': 'school',
  '🎓': 'degree',
  '🧮': 'abacus',
  '📁': 'folder',
  '📋': 'clipboard',
  '🖨': 'print',
  '🏢': 'office',
  '💼': 'briefcase',
  '📰': 'news',
  '🔬': 'science',
  '🌏': 'globe',
  '📈': 'chart',
  '🐾': 'pet',
  '🐶': 'dog',
  '🐱': 'cat',
  '🐰': 'rabbit',
  '🐠': 'aquarium',
  '🦜': 'bird',
  '👶': 'baby',
  '🍼': 'babybottle',
  '🚼': 'pram',
  '🧸': 'teddy',
  '🎠': 'carousel',
  '🖍': 'crayon',
  '💰': 'fees',
  '💵': 'cash',
  '💸': 'spent',
  '🪙': 'coin',
  '🏦': 'bank',
  '💳': 'creditcard',
  '⚖': 'law',
  '🪪': 'idcard',
  '🛂': 'passport',
  '💱': 'exchange',
  '📮': 'post',
  '📝': 'memo',
  '📌': 'pin',
  '⭐': 'star',
  '✨': 'sparkles',
  '🚬': 'smoke',
  '⏰': 'alarm',
  '🤝': 'paid',
  '🔒': 'lock',
  '🌴': 'beach',
  '⛱': 'beach',
  '🐚': 'beach',
  '🐬': '~travel',
  '🌅': 'beach',
  '⛰': 'mountain',
  '🗻': 'mountain',
  '🧗': 'trek',
  '🥳': '~party',
  '🥂': 'cheers',
  '🍶': '~booze',
  '🌸': 'flowers',
  '🌷': 'flowers',
  '🌼': 'flowers',
  '🍙': 'rice',
  '🍴': '~meal',
  '😋': '~meal',
  '🤤': '~meal',
  '🍏': '~fruit',
  '🍐': '~fruit',
  '🫐': '~fruit',
  '🍒': '~fruit',
  '🍑': '~fruit',
  '🥝': '~fruit',
  '🥖': 'bread',
  '🚕': 'cab',
  '🚘': 'car',
  '🚍': 'bus',
  '🚎': 'bus',
  '🚆': 'train',
  '🚅': 'train',
  '🚉': 'train',
  '🛬': 'flight',
  '🛩': 'flight',
  '🚢': 'ferry',
  '🧭': '~travel',
  '🏩': 'hotel',
  '🗝': 'key',
  '🌱': '~house',
  '📞': 'phone',
  '📸': '~gadget',
  '📃': 'bill',
  '🥿': 'shoes',
  '☂': 'umbrella',
  '🎥': 'movie',
  '📽': 'movie',
  '🎵': 'music',
  '🏊': 'swim',
  '🏄': 'beach',
  '💪': 'gym',
  '🧘': 'gym',
  '💇': 'haircut',
  '💅': '~beauty',
  '💆': '~beauty',
  '🧖': '~beauty',
  '🤒': '~medical',
  '🤕': '~medical',
  '📕': '~study',
  '🖋': 'pen',
  '📎': '~study',
  '🐕': 'dog',
  '🐩': 'dog',
  '🐈': '~pets',
  '🦴': '~pets',
  '🐦': '~pets',
  '🐹': '~pets',
  '🏧': 'cash',
  '🎇': '~festival',
  '🕉': 'temple',
  '🎅': '~festival',
  '🐣': '~festival',
  '🎃': '~party',
  '👰': 'wedding',
  '🤵': 'wedding',
  '💑': '~gift',
};

/// Pictures in words, where the ID doesn't say it already.
const pictureNames = {
  'dinner': 'fork and knife with plate',
  'curry': 'curry rice',
  'noodles': 'steaming bowl',
  'pot': 'pot of food',
  'paella': 'shallow pan of food',
  'rice': 'cooked rice',
  'takeout': 'takeout box',
  'bento': 'bento box',
  'burger': 'hamburger',
  'fries': 'french fries',
  'roll': 'burrito',
  'wrap': 'stuffed flatbread',
  'hotdog': 'hot dog',
  'salad': 'green salad',
  'drumstick': 'poultry leg',
  'steak': 'cut of meat',
  'prawns': 'fried shrimp',
  'skewers': 'oden',
  'breakfast': 'pancakes',
  'eggs': 'cooking',
  'tea': 'teacup without handle',
  'coffee': 'hot beverage',
  'boba': 'bubble tea',
  'juice': 'beverage box',
  'soda': 'cup with straw',
  'coconutwater': 'mate',
  'drinks': 'tropical drink',
  'beer': 'beer mug',
  'cheers': 'clinking beer mugs',
  'wine': 'wine glass',
  'cocktail': 'cocktail glass',
  'whisky': 'tumbler glass',
  'champagne': 'bottle with popping cork',
  'icecream': 'ice cream',
  'softice': 'soft ice cream',
  'gola': 'shaved ice',
  'cakeslice': 'shortcake',
  'donut': 'doughnut',
  'chocolate': 'chocolate bar',
  'groceries': 'shopping cart',
  'greens': 'leafy green',
  'corn': 'ear of corn',
  'chilli': 'hot pepper',
  'capsicum': 'bell pepper',
  'nuts': 'peanuts',
  'apple': 'red apple',
  'orange': 'tangerine',
  'milk': 'glass of milk',
  'cheese': 'cheese wedge',
  'honey': 'honey pot',
  'grain': 'sheaf of rice',
  'meat': 'meat on bone',
  'tissue': 'roll of paper',
  'lotion': 'lotion bottle',
  'store': 'convenience store',
  'canned': 'canned food',
  'cab': 'oncoming taxi',
  'auto': 'auto rickshaw',
  'car': 'automobile',
  'suv': 'sport utility vehicle',
  'busstop': 'bus stop',
  'train': 'high-speed train',
  'flight': 'airplane',
  'takeoff': 'airplane departure',
  'bike': 'motor scooter',
  'motorbike': 'motorcycle',
  'kick': 'kick scooter',
  'petrol': 'fuel pump',
  'charging': 'electric plug',
  'road': 'motorway',
  'parking': 'p button',
  'ship': 'passenger ship',
  'truck': 'delivery truck',
  'boarding': 'ticket',
  'stay': 'bed',
  'bell': 'bellhop bell',
  'trip': 'luggage',
  'cottage': 'house with garden',
  'camp': 'camping',
  'beach': 'beach with umbrella',
  'island': 'desert island',
  'mountain': 'snow-capped mountain',
  'sunrise': 'sunrise over mountains',
  'rent': 'house',
  'flat': 'houses',
  'sofa': 'couch and lamp',
  'plant': 'potted plant',
  'clean': 'broom',
  'bath': 'bathtub',
  'repair': 'hammer and wrench',
  'paint': 'paintbrush',
  'bin': 'wastebasket',
  'frame': 'framed picture',
  'clock': 'mantelpiece clock',
  'coldbox': 'ice',
  'extinguisher': 'fire extinguisher',
  'power': 'light bulb',
  'bolt': 'high voltage',
  'plug': 'electric plug',
  'water': 'droplet',
  'tap': 'potable water',
  'gas': 'fire',
  'wifi': 'satellite antenna',
  'signal': 'antenna bars',
  'internet': 'globe with meridians',
  'phone': 'mobile phone',
  'tv': 'television',
  'insurance': 'shield',
  'cover': 'umbrella with rain drops',
  'ac': 'snowflake',
  'bill': 'receipt',
  'shopping': 'shopping bags',
  'mall': 'department store',
  'tag': 'label',
  'tshirt': 't-shirt',
  'shirt': 'necktie',
  'kurta': 'womans clothes',
  'shoes': 'running shoe',
  'boots': 'mans shoe',
  'sandals': 'womans sandal',
  'heels': 'high-heeled shoe',
  'slippers': 'thong sandal',
  'cap': 'billed cap',
  'hat': 'womans hat',
  'desktop': 'desktop computer',
  'mouse': 'computer mouse',
  'headphones': 'headphone',
  'gem': 'gem stone',
  'umbrella': 'closed umbrella',
  'torch': 'flashlight',
  'disc': 'optical disk',
  'ticket': 'admission tickets',
  'movie': 'popcorn',
  'clapper': 'clapper board',
  'music': 'musical notes',
  'mic': 'microphone',
  'piano': 'musical keyboard',
  'videogame': 'video game',
  'cricket': 'cricket game',
  'game': 'soccer ball',
  'pingpong': 'ping pong',
  'pool': 'pool 8 ball',
  'darts': 'bullseye',
  'golf': 'flag in hole',
  'boxing': 'boxing glove',
  'skates': 'ice skate',
  'trek': 'hiking boot',
  'ferris': 'ferris wheel',
  'coaster': 'roller coaster',
  'circus': 'circus tent',
  'museum': 'classical building',
  'fishing': 'fishing pole',
  'diving': 'diving mask',
  'swim': 'goggles',
  'surf': 'water wave',
  'cards': 'joker',
  'dice': 'game die',
  'chess': 'chess pawn',
  'casino': 'slot machine',
  'club': 'mirror ball',
  'party': 'party popper',
  'confetti': 'confetti ball',
  'art': 'artist palette',
  'theatre': 'performing arts',
  'puzzle': 'puzzle piece',
  'map': 'world map',
  'camel': 'two-hump camel',
  'paraglide': 'parachute',
  'cablecar': 'aerial tramway',
  'health': 'pill',
  'doctor': 'stethoscope',
  'dentist': 'tooth',
  'injection': 'syringe',
  'bandage': 'adhesive bandage',
  'blood': 'drop of blood',
  'xray': 'x-ray',
  'lab': 'test tube',
  'heart': 'red heart',
  'gym': 'person lifting weights',
  'yoga': 'lotus',
  'haircut': 'barber pole',
  'comb': 'hair pick',
  'gift': 'wrapped gift',
  'cake': 'birthday cake',
  'flowers': 'sunflower',
  'shagun': 'red envelope',
  'card': 'love letter',
  'chocolates': 'heart with ribbon',
  'diya': 'diya lamp',
  'temple': 'hindu temple',
  'pray': 'folded hands',
  'beads': 'prayer beads',
  'xmas': 'christmas tree',
  'lantern': 'red paper lantern',
  'donation': 'reminder ribbon',
  'book': 'open book',
  'notebook': 'notebook with decorative cover',
  'degree': 'graduation cap',
  'folder': 'file folder',
  'print': 'printer',
  'office': 'office building',
  'news': 'newspaper',
  'science': 'microscope',
  'globe': 'globe showing asia-australia',
  'chart': 'chart increasing',
  'pet': 'paw prints',
  'dog': 'dog face',
  'cat': 'cat face',
  'rabbit': 'rabbit face',
  'aquarium': 'tropical fish',
  'bird': 'parrot',
  'babybottle': 'baby bottle',
  'pram': 'baby symbol',
  'teddy': 'teddy bear',
  'carousel': 'carousel horse',
  'fees': 'money bag',
  'cash': 'dollar banknote',
  'spent': 'money with wings',
  'creditcard': 'credit card',
  'law': 'balance scale',
  'idcard': 'identification card',
  'passport': 'passport control',
  'exchange': 'currency exchange',
  'post': 'postbox',
  'other': 'receipt',
  'pin': 'pushpin',
  'smoke': 'cigarette',
  'alarm': 'alarm clock',
  'paid': 'handshake',
  'lock': 'locked',
};

/// `picture weight category?:word,word`. 7093 words and phrases.
const wordsText = '''
abacus 2:coaching
abacus 3:abacus,calculator,math,tutor
ac 2 home:a c,ac,cooler
ac 3 home:ac gas,ac repair,air conditioner,aircon,new ac,table fan
ambulance 2:accident,emergency
ambulance 3:ambulance
apple 1:apple
apple 2:seb
apple 3:सफरचंद
aquarium 2:aquarium
aquarium 3:fish food,fish tank,goldfish
art 2:art,canvas
art 3:face paint,face painting,painting class,pottery,water colour
art 3 health:tattoo
auto 2:toto
auto 3:auto,auto ka bhada,auto ka kiraya,autorickshaw,namma yatri,ola auto,rapido auto,ricksha,rickshaw,rickshaw ka bhada,rickshaw ka kiraya,rikshaw,rixa,tuk tuk,tuktuk,uber auto,آٹو,رکشہ,आटो,ऑटो,रिक्शा,रिक्षा,অটো,রিকশা,রিক্সা,ਆਟੋ,ਰਿਕਸ਼ਾ,રિક્ષા,ଅଟୋ,ஆட்டோ,ఆటో,ಆಟೊ,ಆಟೋ,ഓട്ടോ
avocado 2:avocado,butter fruit
avocado 3 food:avocado toast,guacamole
baby 2:baby
baby 3:babysitter,babysitting,childcare,creche,day care,daycare,nanny
baby 3 gifts:annaprashan,baby shower,babyshower,barsala,choroonu,dohale jevan,gender reveal,godh bharai,kaathu kuthu,mukhe bhaat,mundan,naming ceremony,namkaran,seemantham,valaikappu
babybottle 3:baby food,baby milk,baby wipe,cerelac,diaper,formula milk,huggies,mamypoko,nappies,pampers,डायपर
backpack 2 stay:backpacking
backpack 3:backpack,bagpack,duffel,gym bag,jhola,rucksack,school bag,skybag,wildcraft
badminton 2:court,court rent,racket,racquet,shuttle
badminton 3:badminton,shuttlecock
bagel 3:bagel
balloon 1 fun:bday party,birthday party
balloon 2:b day,bday,birthday,janamdin
balloon 3:baby shower decoration,balloon,birthday decor,water balloon
banana 2:aratipandu,balehannu,banana,kela,kele,vazhaipazham
banana 3:ethapazham,केले
banana 3 food:pazham pori,pazhampori
bandage 2:dressing,mask
bandage 3:bandage,bandaid,betadine,first aid,savlon
bank 1:लोन
bank 2:auto debit,bank,finance,hapta,hdfc,icici,installment,interest,karza,kist,kotak,sbi,vatti,कर्ज,हप्ता,હપ્તો
bank 3:byaaj,byaj,check book,cheque,emi,karz,kisht,loan,net banking,palisha,pass book,vaddi,vyaj,قرض,किस्त
basket 1:supplies
basket 2:essentials
basket 3:household items
basketball 3:basket ball,basketball
bath 3:towel
battery 2:batteries,battery,ups
battery 3:inverter
battery 3 shopping:power bank
battery 3 transport:bike battery,car battery
beach 1:beach
beach 3:beach chair
beads 3:rudraksha
beans 2:beans,bele,chana,chickpea,daal,dal,dhal,lentil,matar,mutter,paruppu,peas,pulses,rajma,soya,soyabean,sprouts,دال,डाळ,दाल,పప్పు
beans 3:horse gram,kandi pappu,kandipappu,meal maker,parippu,பருப்பு
beer 2:bira,brew,corona,pint,pitcher
beer 3:beer,biergarten,brewery,budweiser,byg brewski,carlsberg,chang,doolally,effingut,guinness,heineken,hoegaarden,ipa,ironhill,kingfisher,microbrewery,oktoberfest,singha,toit,tuborg
bell 2:resort
bell 3:club mahindra
bento 2:dabba,mess
bento 3:bento,dabbawala,hostel food,hostel mess,lunch box,lunchbox,mess fee,pg food,tiffin
bento 3 home:tiffin box,tupperware
bicycle 2:cycle
bicycle 3:bicycle,citi bike,cycle rent,cycle rental
bicycle 3 family:kids cycle,tricycle
bicycle 3 fun:cycling
bike 2:activa,bike,ebike,electric scooter,scooter,scooty,two wheeler,vespa
bike 3:activa rent,bike ka kiraya,bike on rent,bike rent,bike rental,bike taxi,bike wash,gojek,ola bike,ola electric,ola scooter,rapido,rent a bike,rental bike,scooter rent,scooter rental,scooty on rent,scooty rent,scooty rental,uber bike,uber moto,yulu
bill 1:bil,bill,bils,invoice,بل,बिल,বিল,ਬਿੱਲ,બિલ,ବିଲ,பில்,బిల్లు,ಬಿಲ್,ബിൽ
bill 2 food:service charge
bin 1:bhangar
bin 2:bin,kabadi,moyla,raddi,rubbish,waste
bin 3:dustbin,garbage,garbage bag,kachra,kachre,kooda,kuda,kude,kuppai,trash,trash bag,کچرا,कचरा,कूड़ा
bin 3 groceries:bin bag,dustbin bag,dustbin cover,garbage cover
bird 3:bird,parrot
bird 3 fun:bird park,bird sanctuary
blood 2:khoon
blood 3:blood,blood sugar,blood test,diabetes,glucometer,sugar test
boarding 2:boarding,round trip,ticket booking,ticket to,tickets to
boarding 3:cleartrip,easemytrip,ixigo,return ticket,ticket home,tickets home,travel pass,travel ticket,trip ticket
boba 3:banana shake,boba,bubble tea,cold brew,cold coffee,drunken monkey,falooda,faluda,frappe,frappuccino,frozen bottle,gong cha,jigarthanda,keventers,mango shake,milk shake,milk tea,milkshake,shake,smoothie,strawberry shake,thickshake
bolt 2:dg,solar
bolt 3:generator
bolt 3 home:fuse,mosquito bat
book 3:book club,comic,cook book,kindle,novel
books 1:boi
books 2:book,book fair
books 3:books,bookshop,bookstore,chopdi,crossword,kitab,library,ncert,pustak,pustakalu,puthagam,reading room,textbook,کتاب,किताब,पुस्तक,বই,ਕਿਤਾਬ,પુસ્તક,ବହି,புத்தகம்,పుస్తకం,పుస్తకాలు,ಪುಸ್ತಕ,പുസ്തകം
books 3 home:bookshelf
boots 2:woodland
boots 3:bata,boot,cobbler,loafer,metro shoes
bouquet 3:bouquet,florist,flower,mothers day,womens day
bowling 3:bowling
boxing 3:boxing,karate,punching bag,taekwondo
bread 1:pav
bread 2:bread
bread 2 food:bun,toast
bread 3:rusk,sourdough
bread 3 food:banana bread,bun butter jam,bun maska,garlic bread,keema pav,masala pav
breakfast 2:bacon
breakfast 3:chow chow bath,crepe,dennys,idli,idlies,idly,ihop,malpua,pan cake,pancake,இட்லி,ఇడ్లీ,ಇಡ್ಲಿ,ഇഡ്ഡലി
brick 2:ceiling,contractor,majdoori,mazdoor
brick 3:brick,cement,construction,labour,mason,mistri,raj mistri,rajmistri,renovation,seepage,thekedar,tile,waterproofing
briefcase 1:client
briefcase 2:business,career,conference,interview,linkedin
briefcase 3:freelancer,internship
broccoli 2:broccoli,brocolli,cauliflower,gobi
broccoli 3:cauli flower,phulkopi,फूल गोभी,ফুলকপি
bucket 2:balti,bucket,pocha,wiper
bucket 3:mop
burger 2:bk
burger 3:burger,cheese burger,cheeseburger,chicken burger,dabeli,five guys,hamburger,hard rock cafe,in n out,jumbo king,jumboking,mac d,maccas,macd,mc donald,mcd,mcdonald,shake shack,vada pao,vada pav,vadapav,wada pav,wendys
bus 2:hop,hop on hop off,monthly pass,rtc,travels
bus 2 education:industrial visit
bus 3:abhibus,ac bus,ac sleeper,apsrtc,bmtc,brts,bus,bus ka kiraya,cityflo,dtc,flixbus,greyhound,hrtc,intrcity,ksrtc,nuego,orange travels,pmpml,redbus,school bus,semi sleeper,shivneri,tgsrtc,tnstc,vayu vajra,volvo,vrl,zingbus,بس,बस,বাস,ਬੱਸ,બસ,ବସ,பஸ்,பேருந்து,బస్సు,ಬಸ್,ബസ്
bus 3 education:transport fee
busstop 1:bus stand,bus station,bus stop,busstand,isbt
butter 2:benne,butter,ghee,makhan,nei,neyyi,tup,tuppa,நெய்
butter 3:ghi,toop,گھی,घी,तूप,ਘਿਓ,ઘી
cab 1:bolt
cab 2:driver,grab,outstation,to airport
cab 3:airport drop,airport pickup,airport to home,airport to hotel,airport transfer,blusmart,bolt cab,bolt ride,bolt to,cab,cab ka kiraya,cab rent,careem,driver batta,driver beta,drop home,gari bhara,hotel to airport,indrive,kaali peeli,kali peeli,lyft,ola,savaari,taxi,taxi ka kiraya,taxy,texi,uber,ubr,waymo,yatri sathi,ٹیکسی,गाडी भाडे,टैक्सी,গাড়ি ভাড়া
cablecar 3:ba na hills,bana hills,cable car,cablecar,chair lift,chairlift,gondola,rope way,ropeway,udan khatola,zip line,zipline,ziplining
cake 2:huttu habba,janmadivas,jonmodin,pirandha naal,pirannal,pirantha naal,puttina roju,salgirah,vadhdivas,سالگرہ,जन्मदिन,वाढदिवस,জন্মদিন,ਜਨਮ ਦਿਨ,જન્મદિવસ,ଜନ୍ମଦିନ,பிறந்த நாள்,పుట్టినరోజు,ಹುಟ್ಟು ಹಬ್ಬ,പിറന്നാൾ
cake 3:bento cake,birthday candle,cake,cake cutting,monginis
cakeslice 3:bebinca,brownie,cheese cake,cheesecake,chena poda,chhena poda,fruit cake,honey cake,mio amore,pastries,pastry,plum cake,theobroma,tiramisu
calendar 1:monthly,plan,renewal
calendar 2:auto pay,auto renewal,autopay,family plan,membership,subscription
calendar 3:app store,chat gpt,google play,play store,swiggy one,zomato gold
camel 3:camel,desert safari
camera 2:photo
camera 3:camera,camera rent,drone,dslr,gopro,passport photo,passport size photo,photographer,photoshoot,ring light,tripod,videographer,webcam
camera 3 fun:camera fee,camera ticket
camera 3 home:cctv
camera 3 transport:dashcam
camp 2:camp,camping,fire wood,firewood
camp 3:bon fire,campsite,sleeping bag
camp 3 fun:bonfire,camp fire,campfire
candle 2:candle
candle 3:room freshener,tea light,tealight
candle 3 groceries:freshener,machis,match box,matchbox,odonil,room spray
candy 2:candies,candy,halwai,katli,mishti
candy 3:barfi,chewing gum,chikki,coconut burfi,diwali sweet,gajak,ghevar,inippu,kaju katli,kalakand,milk cake,milk sweet,mishthan,mithai,mithaiwala,mohanthal,mouth freshener,mysore pak,mysorepak,nolen gur,palkova,panjiri,peda,pedha,petha,pootharekulu,pulla reddy,putharekulu,revdi,rewri,soan papdi,sohan papdi,son papdi,sonpapdi,sweet box,sweet shop,sweets,tilgul,tilkut,toffee,مٹھائی,मिठाई,মিষ্টি,ਮਿਠਾਈ,મીઠાઈ,ମିଠା,இனிப்பு,స్వీట్లు,മിഠായി
canned 2:canned,tinned
canoe 2:canoe
canoe 2 fun:dal lake
canoe 3:naav,nauka
canoe 3 fun:canoeing,coracle,kayak,kayaking,rafting,shikara
cap 2:cap
cap 3:topi
capsicum 2:capsicum
capsicum 3:bell pepper,shimla mirch
car 1:drive,swift,कार,கார்
car 2:car,driving,dzire,electric car,gaadi,gadi,gari,vandi,vehical,vehicle,water wash,گاڑی,गाड़ी,गाडी,গাড়ি,ਗੱਡੀ,ગાડી,ଗାଡ଼ି,வண்டி,కారు,ಕಾರು,വണ്ടി
car 2 fun:f1
car 3:acting driver,battery car,blablacar,car ac,car accessories,car cleaner,car cleaning,car cover,car ka kiraya,car on rent,car pool,car rent,car rental,car wash,car washing,carpool,carpooling,denting painting,driver salary,gaadi bhada,gaadi ka bhada,gaadi ka kiraya,gaadi rent,gadi bhada,gadi ka kiraya,gadi rent,golf cart,headlight,number plate,pollution certificate,pollution check,puc,quick ride,rent a car,rental car,revv,seat cover,self drive,side mirror,turo,vandi vaadagai,vandi vadagai,vehicle rent,zoom car,zoomcar,गाड़ी का किराया
car 3 education:driving class,driving lesson,driving school,driving test
car 3 fun:car race,gokarting,kart,karting
car 3 money:car emi,car loan
card 3:greeting card,invitation,lagna patrika,pelli patrika
cards 2:cards,taash
cards 3:playing card,poker,teen patti,uno
carousel 3:bouncy castle,play area,play ground,play zone
carousel 3 fun:trampoline
carrot 2:beetroot,carrot,gajar,mooli,radish
cash 1:advance,dabbu,dabbulu,duddu,jeetam,jeetham,kaash,kaasu,money,pagaar,paisa,paise,panam,poisa,rupaye,salary,sambala,sambalam,taka,tanka,tankha,tankhwah,تنخواہ,پیسے,तनख्वाह,पगार,पैसे,টাকা,বেতন,ਤਨਖਾਹ,ਪੈਸੇ,પગાર,પૈસા,ଟଙ୍କା,ଦରମା,சம்பளம்,பணம்,జీతం,డబ్బులు,ದುಡ್ಡು,ಸಂಬಳ,പണം,ശമ്പളം
cash 2:cash,withdrawal
cash 3:atm
cash 3 food:delivery tip,waiter tip
cash 3 transport:driver bata,driver tip
casino 1:satta
casino 2:bet
casino 3:casino,jua,juaa,lottery
castle 2 fun:castle,fort,fort entry,palace
castle 3 fun:palace entry,palace ticket
cat 1:billi
cat 2:litter
cat 3:billi ka khana,cat,cat vaccine,kitten,whiskas
chair 2:kursi,table
chair 3:chair,coffee table,computer table,desk,dining table,stool,study table,tea table
champagne 3:champagne,chandon,moet,prosecco
charging 2:charging,ev
charging 3:supercharger
chart 2:cursor,notion,zoom
chart 3:copilot,github,photoshop
chart 3 bills:chatgpt,claude,gemini,gpt,microsoft office,ms office,perplexity
chart 3 money:share market,stock market
cheers 2:cheers,drink,tgif
cheers 3:drinks at,irish house,wetherspoon
cheese 2:cheese,paneer,tofu
cheese 3:chhena,cottage cheese,पनीर
chess 3:chess
chilli 1:mustard,spice
chilli 2:chilli,elaichi,jeera,masala,milagai,mirchi,pachimirchi,pasupu,pepper,podi,spices,turmeric
chilli 3:biryani masala,chaat masala,curry powder,haldi powder,mirapakaya,pav bhaji masala,rasam powder,sambar powder,मसाले,मिर्च
chocolate 2:choco,nutella,truffle
chocolate 3:cadbury,chocolate,dairy milk,diary milk,energy bar,hershey,kit kat,kitkat,lindt,protein bar
chocolates 3:ferrero
church 2:church
church 3:easter
circus 3:circus,exhibition,expo,magician
clapper 2:film
clapper 3:movie rent
clean 1:didi
clean 2:clean,cleaner,cleaning,helper,naukar
clean 3:akka salary,aunty salary,bai,bai pagar,bai salary,bartan wali,broom,cook salary,dhuni bhandi,didi salary,house help,househelp,housekeeping,insta help,instahelp,jhadoo,jhadu,jolikkari,kaam wali,kaamwali,kajer,kajer didi,kajer lok,kajer mashi,kajer masi,kam wali,kelasadavalu,made salary,maid,maid salary,mane kelasa,maushi,molkarin,moushi,naukrani,pagar,pani manishi,pest control,safai,snabbit,sweeper,vacuum,velaikari,صفائی,काम वाली,मोलकरीण,सफाई,কাজের লোক,ਸਫ਼ਾਈ,ਸਫਾਈ,કામ વાળી,வேலைக்காரி,పనిమనిషి,ಮನೆ ಕೆಲಸ,വേലക്കാരി
clipboard 2:exam,homework,pariksha,project,thesis
clipboard 3:admit card,application form,assignment,cat exam,entrance test,gate exam,gmat,gre,hall ticket,jee,mock test,neet,porikkha,test series,thervu,upsc,परीक्षा
clock 3:clock
club 2:club
club 3:cover charge,disco,nightclub,vip table
coaster 3:disney world,disneyland,essel world,ferrari world,imagica,imagicaa,ramoji,roller coaster,theme park,universal studios,water park,waterpark,wonderla
coat 2:jumper,thermal
coat 3:blazer,cardigan,coat,hoodie,jacket,north face,sweater,sweatshirt,windcheater,woollen
cocktail 2:absolut,martini,rooftop
cocktail 3:bartender,bloody mary,bombay sapphire,breezer,cocktail,curlies,gin,grey goose,liit,long island,long island iced tea,magic moments,margarita,martins corner,mojito,negroni,pina colada,smirnoff,spritz,thalassa,tito,titos,vodka
coconut 2:coconut,kobbari,kobbarikaya,naral,nariyal,narkel,tenginakai,thengai
coconutwater 3:coconut water,daab,elaneer,ilaneer,karikku,kobbari bondam,kobbari neellu,nariyal paani,nariyal pani,tender coconut,yelaneeru,नारियल पानी,இளநீர்,ಎಳನೀರು
coffee 2:cafe,کافی
coffee 2 groceries:paper cup
coffee 2 home:mug
coffee 3:americano,barista,blue tokai,cappuccino,capucino,ccd,coffee,espresso,flat white,hot chocolate,kaapi,kopi,latte,mocha,nescafe,sbux,starbucks,third wave,tim hortons,zepto cafe,कॉफ़ी,कॉफी,কফি,ਕੌਫੀ,કોફી,କଫି,காபி,కాఫీ,ಕಾಫಿ,കാപ്പി
coffee 3 groceries:bru,coffee powder
coffee 3 home:coffee machine,coffee maker,coffee mug
coin 1:bachat,khulla,stock
coin 2:chhutta,chillara,fd,khuchro,saving,sip,చిల్లర
coin 2 food:tip
coin 3:bakshish,bitcoin,chillar,crypto,fixed deposit,groww,gullak,investment,mutual fund,zerodha
coin 3 family:pocket money
coldbox 2 groceries:frozen,ice
coldbox 3:freezer,fridge,refrigerator
coldbox 3 groceries:ice bag
coldbox 3 stay:mini bar
comb 2:comb,hair
comb 3:clutcher,hair color,hair colour,hair dryer,hairband,keratin,minoxidil,scrunchie,smoothening,straightener
comb 3 shopping:hair band
confetti 1:celebration
confetti 2:popper
cookie 3:anarsa,ariselu,biscoff,biscuit,biskut,cookie,good day,hide and seek,hide n seek,macaron,marie gold,naan khatai,nan khatai,nankhatai,oreo,parle g,shakarpara,shankarpali,thekua
corn 2:corn
corn 3:baby corn,corn flower
corn 3 food:bhutta,crispy corn,masala corn,sweet corn
cottage 2:bnb,bungalow,cabin,cottage,farm house,farmhouse,farmstay,guest house,guesthouse,holiday home,home stay
cottage 3:farmhouse rent
cover 3:acko,policies,policy,policybazaar,warranty
crab 3:crab,kekda,lobster
crayon 2:craft,drawing,sticker
crayon 3:crayon,summer camp
creditcard 1:credit
creditcard 2:card payment,cc
creditcard 3:amex,card bill,cred,credit card,creditcard,debit card,pay later,visa card
cricket 2:bat
cricket 3:cricket,ipl,net practice,क्रिकेट
croissant 2:baker,bakery,khari
croissant 3:cinnabon,cinnamon roll,croissant,crossaint,greggs,khara bun
crutch 2:ankle
crutch 3:chiropractor,crutch,fracture,injury,knee,ortho,orthopedic,physio,physiotherapist,physiotherapy,wheel chair,wheelchair
cucumber 1:karela
cucumber 2:cucumber,dudhi,kakdi,kheera,lauki,parwal,pavakkai,potol,turai,zucchini
cucumber 3:gourd
cupcake 1 groceries:baking
cupcake 3:cup cake,cupcake,mawa cake,muffin
curry 1:arsalan,mandi,paradise
curry 2:aloo gobi,aloo matar,banana leaf,bawarchi,bhuna,butter paneer,chole,daal chawal,dal chawal,dal rice,gosht,gravy,jhol,keema,kolhapuri,koora,malvani,mangsho,meals,mix veg,north indian,side dish,thai,కూర
curry 3:aloo dum,aloo ke gutke,aloo posto,alur dom,aminia,anda curry,anjappar,avial,baingan bharta,behrouz,bhindi masala,biryani,briyani,butter chicken,butter masala,butter paneer masala,champaran meat,champaran mutton,chana masala,changezi,chettinad,chicken biryani,chicken briyani,chicken chaap,chicken curry,chicken kosha,chicken masala,chokhi dhani,chole chawal,copper chimney,curries,curry,dal bhaat,dal bhat,dhansak,dishoom,dum aloo,egg biryani,egg curry,egg masala,eromba,fish curry,fish thali,gatte ki sabzi,ghugni,gongura mutton,gutti vankaya,hotel empire,jadoh,jalfrezi,jeera aloo,kadhi chawal,kadi chawal,kaju curry,kaju masala,kathiyawadi,katsu,ker sangri,kofta,kootu,korma,kulambu,kushka,kuzhambu,kuzhimandi,laal maas,lababdar,lal maas,maach bhaat,macher jhol,makhani,masor tenga,matar paneer,meen curry,military hotel,misal,moti mahal,mughlai,mushroom masala,mutter paneer,mutton biryani,mutton briyani,mutton curry,naatu kodi,nandhana palace,natu kodi,onam sadhya,onam sadya,palak paneer,paneer bhurji,paneer butter masala,paneer masala,pav bhaji,pavbhaji,pista house,pithla,poriyal,pulusu,ragda,rajma chawal,rajma rice,rassa,rice plate,rogan josh,roti sabji,roti sabzi,saag aloo,saoji,shah ghouse,shahi paneer,sorpotel,thalappakatti,thali,tikka masala,undhiyu,usal pav,varan bhat,vindaloo,wazwan,xacuti,zunka,بریانی,बिरयानी,बिर्याणी,বিরিয়ানি,બિરયાની,ବିରିୟାନି,பிரியாணி,బిర్యాని,బిర్యానీ,ಬಿರಿಯಾನಿ,ബിരിയാണി
custard 2:kesari,seviyan,sheera
custard 3:amrakhand,basundi,carrot halwa,cham cham,creme brulee,custard,firni,fruit cream,gajar halwa,gajar ka halwa,gajrela,gulab jamoon,gulab jamun,gulabjamun,halwa,jamoon,kala jamun,kesari bath,kheer,lapsi,makhan malai,mishti doi,misti doi,moong dal halwa,mousse,panna cotta,payasam,phirni,pradhaman,pudding,rabri,rajbhog,ras malai,rasagola,rasgulla,rasmalai,rava kesari,rosogolla,sakkarai pongal,shahi tukda,shahi tukra,sheer khurma,sheer korma,shrikhand,sweet pongal
darts 2:shooting
darts 3:archery,dart,laser tag,paint ball,paintball
degree 2:2nd installment,certificate,course,degree,graduation,installment fees
degree 3:btech,certification,convocation,coursera,mba,udemy
degree 3 money:education loan,student loan
dentist 3:aligner,braces,cavity,daant,dental,dentist,rct,root canal,teeth,teeth cleaning,tooth
desktop 1:pc
desktop 2:monitor
desktop 3:computer,desktop,graphics card
desktop 3 education:computer class
dice 2:bingo
dice 3:board game,carrom,game night,housie,ludo,tambola
dinner 1:plate
dinner 1 home:kitchen
dinner 2 home:fork,knife,knives
dinner 3:candle light,candle light dinner,candlelight,fine dine,fine dining
dinner 3 groceries:disposable,paper plate,use and throw
dinner 3 home:bartan,crockery,cutlery,dinner set,kitchenware,spoon,utensil
disc 2 bills:adobe,canva,figma,microsoft,office 365,software
disc 3:hard disk,hard drive,pen drive,pendrive,sd card,ssd
disc 3 bills:software license
diving 3:scuba,sea walk,snorkelling
diya 1:deepam,havan
diya 2:diya,pooja,puja,vastu,vrat,पूजा,পূজা,પૂજા,ପୂଜା,பூஜை,పూజ,ಪೂಜೆ,പൂജ
diya 3:agarbatti,chauth,chhath,deepavali,dhanteras,dhoop,diwali,dooj,griha pravesh,gruha pravesh,gruhapravesam,gurpurab,homam,incense,karpooram,pooja thali,puja thali,rangoli,samagri,thread ceremony,upanayanam,vilakku,vratam,दिवाली,ਦੀਵਾਲੀ,દિવાળી,ଦୀପାବଳି,தீபாவளி
doctor 2:checkup,consult,doc,ent,specialist
doctor 3:clinic,consultation,copay,daktar,dawakhana,dermat,dermatologist,doc fee,doctor,dr,gynac,gynecologist,neurologist,nurse,pediatrician,physician,practo,pregnancy,psychiatrist,surgeon,ڈاکٹر,डॉक्टर,ডাক্তার,ਡਾਕਟਰ,ડોક્ટર,ଡାକ୍ତର,டாக்டர்,డాక్టర్,ಡಾಕ್ಟರ್,ഡോക്ടർ
dog 2:kutta,kutte
dog 3:dog,dog biscuit,dog doctor,dog food,dog medicine,dog shampoo,dog vaccination,dog vaccine,drools,kukka,kutte ka khana,pedigree,puppies,puppy
donation 1:hundi
donation 2:chanda,undiyal,चंदा
donation 3:annadanam,chadhava,charity,daan,donate,donation,flood relief,fundraiser,gaushala,kanikkai,ngo,old age home,orphanage,relief fund,sadqa,sambhavana,vargani,zakat,زکوٰۃ,صدقہ,दान,वर्गणी,চাঁদা,ਦਾਨ,દાન,ଚାନ୍ଦା,സംഭാവന
donut 3:adhirasam,badusha,balushahi,churro,donut,doughnut,dunkin,krispy kreme,mangalore bun
door 1:mat
door 2:door,lock
door 3:calling bell,doorbell,doormat,taala
dress 1:nighty
dress 2:boutique,burkha,costume,maxi,shein
dress 3:abaya,burqa,costume rent,dress,frock,gown,jumpsuit,lehenga rent,night suit,one piece,party wear,skirt
drinks 3:aam panna,beach drink,jal jeera,jaljeera,kokum,lemon water,limbu pani,mocktail,naranga vellam,nimbu paani,nimbu pani,rooh afza,roohafza,sarbath,sharbat,sherbet,shikanji,shorbot,sol kadhi,solkadhi,नींबू पानी
drum 2:drum
drum 3:dhol
drum 3 gifts:baraat
drumstick 2:duck,kodi,kukuda,murgi,non veg,nonveg,roast,tandoori,tanduri,مرغی,چکن,चिकन,চিকেন,মুরগি,ਚਿਕਨ,କୁକୁଡ଼ା,ଚିକେନ,சிக்கன்,చికెన్,ಚಿಕನ್,ചിക്കൻ
drumstick 3:afghani chicken,al baik,al faham,albaik,alfaham,broasted,cafreal,chick fil a,chicken 65,chicken broast,chicken chilli,chicken fry,chicken ghee roast,chicken lollipop,chicken nugget,chicken pakoda,chicken popcorn,chicken roast,chicken sukka,chicken tandoori,chicken wing,chili chicken,chilli chicken,chilly chicken,drums of heaven,fried chicken,grill chicken,grilled chicken,hot wing,jollibee,kfc,kfc bucket,kodi vepudu,kombdi,kukkad,leg piece,murg,murgh,nando,nattu kozhi,nugget,pepper chicken,popcorn chicken,popeyes,shawaya,tandoori chicken,tangdi,wings
dumpling 2:gujiya,puff
dumpling 3:bao,chicken momo,chicken puff,dim sum,dimsum,dumpling,egg puff,gyoza,kajjikayalu,karanji,kolukattai,kozhukattai,modak,mommos,momo,momos,momoz,paneer momo,patties,pitha,samosa,singara,tingmo,veg puff,wonton,समोसा,समोसे
egg 1:anday
egg 2:anda,ande,andi,dim,egg,gudlu,kodi guddu,kodiguddu,motte,muttai
egg 3:guddlu,انڈے,अंडा,अंडी,अंडे,ডিম,ਅੰਡੇ,ઈંડા,ଅଣ୍ଡା,முட்டை,కోడిగుడ్లు,ಮೊಟ್ಟೆ,മുട്ട
eggplant 2:aubergine,badanekai,baingan,begun,brinjal,eggplant,kathirikai,vankaya
eggs 2:bhurji
eggs 2 home:tawa
eggs 3:aamlet,anda bhurji,bread omelet,bread omelette,bread omlet,egg bhurji,egg burji,english breakfast,half fry,omelette,omlet,shakshuka
eggs 3 home:fry pan,non stick,nonstick
elephant 3:elephant,zoo
exchange 2:currency,dollar,exchange,usd
exchange 3:forex
extinguisher 3:extinguisher
eye 2:eye,lens
eye 3:aankh,ankh,cataract,eye drop,eye test,lasik,ophthalmologist
falafel 2:appe,bhaji,bonda,cutlet,litti,mudde,paddu,pinni,tikki,wada
falafel 3:aloo bonda,aloo chop,aloo tikki,alu vadi,baati chokha,bajji,batata vada,batata wada,besan laddu,besan ladoo,bhajia,bread pakoda,bread pakora,chicken cutlet,churma,dahi bara,dahi bhalla,dahi bhalle,dahi vada,dahi wada,dahibara,dal baati,dal bafla,dal bati,dhuska,falafel,garelu,gobi 65,gobi manchuria,gobi manchurian,gol gappa,gol gappe,golgappa,goli baje,gup chup,gupchup,hummus,kanda bhaji,kothimbir vadi,laddu,ladoo,ladu,manchuri,manchurian,meatball,mirchi bajji,motichoor,onion bhaji,onion pakoda,onion pakora,paani puri,pakodi,pakora,pani batashe,pani ke batashe,pani poori,pani puri,panipuri,paniyaram,pattice,puchka,punugulu,ragi mudde,sabudana vada,sunnundalu,takoyaki,telebhaja,unniyappam,vada,vadai
fees 1:collection,due,fee,fund
fees 2:commission,committee,gst,kattanam,kitty,registration fee,shulk,tax,فیس,फ़ीस,फीस,ਫ਼ੀਸ,ਫੀਸ,ફી,கட்டணம்,ఫీజు,ಶುಲ್ಕ,ഫീസ്
fees 3:accountant,beesi,bhishi,ca fee,cheeti,chit,chitfund,chitty,custom duty,customs,inti pannu,it return,itr,kameti,ksfe,pool money,seettu,tds,veettu vari,ചിട്ടി
ferris 2:jhula
ferris 3:amusement,carnival,fair,ferris wheel,giant wheel,jatra,joy ride,london eye,mela,numaish
ferry 2 stay:house boat
ferry 3:ferry,makruzz,roro,water metro,water taxi
fireworks 2:31st night,new year,nye
fireworks 2 gifts:cracker
fireworks 3:fatakda,firework,phatake,tapasulu,पटाखे,फटाके,ફટાકડા,பட்டாசு
fireworks 3 gifts:firecracker,pataka,patakhe,pattasu,phuljhadi,sparkler
fish 2:chepalu,fish,hilsa,karuvadu,maach,mach,machli,meen,salmon,shutki,tuna,vanjaram
fish 2 food:bombil,trout
fish 3:ayala,bangda,ilish,karimeen,maachh,machhi,masoli,mathi,meen kadai,pomfret,rohu,surmai,مچھلی,मछली,मासे,মাছ,ਮੱਛੀ,ମାଛ,மீன்,చేపలు,ಮೀನು,മീൻ
fish 3 food:amritsari fish,apollo fish,bombay duck,fish and chips,fish fry,gomantak,meen fry,pomfret fry,rava fry,shorshe ilish,surmai fry
fishing 3:fishing
flat 1:flat,floor
flat 2:apartment,apt,association,condo,guard,lift,maintainance,maintance,maintanence,maintenance,society
flat 3:chowkidar,corpus,hoa,nobroker,rwa,stanza living,watchman,zolo
flat 3 money:council tax,property tax
flatbread 1:puri
flatbread 2:kottu,kuttu,luchi,mtr,murthal,pathiri,poli,poppadom,south indian
flatbread 2 groceries:appalam,batter,papad,papads
flatbread 3:adyar ananda bhavan,aloo parantha,aloo paratha,aloo puri,amrik sukhdev,ananda bhavan,appam,benne dose,besan cheela,besan chilla,bhakri,bhatura,bobbatlu,butter naan,chapati,chappathi,dosa,dosai,egg dosa,fulka,garlic naan,ghee roast,holige,khakhra,kuboos,kulcha,masala dosa,masala dose,masala papad,matar kulcha,moong dal chilla,naan,obbattu,onion dosa,paneer paratha,parantha,paratha,parotta,patishapta,pesarattu,phulka,poori,porota,puran poli,puranpoli,puri bhaji,puri sabzi,ram ki bandi,rameshwaram cafe,roti,rotla,rotli,rotti,ruti,sagar ratna,sangeetha,sangeetha veg,set dose,sheermal,thalipeeth,thepla,udupi,uthappam,uttapam,uttappa,روٹی,पोळी,रोटी,পরোটা,রুটি,ਰੋਟੀ,રોટલી,ରୁଟି,தோசை,దోశ,ದೋಸೆ,ദോശ
flatbread 3 groceries:dosa maavu,dosa mavu,idli maavu,idly batter
flight 1:viman
flight 2:skyscanner
flight 3:aeroplane,air arabia,air asia,air fare,air india,air ticket,airasia,airfare,airindia,airline,airplane,airways,akasa,akasa air,business class,easyjet,emirates,etihad,flight,flydubai,hawai jahaz,indigo,lufthansa,plane ticket,ryanair,scoot ticket,seaplane,seat selection,spice jet,spicejet,vietjet,vimanam,vistara,web check in,web checkin,विमान,हवाई जहाज,हवाई जहाज़
flowers 1:phule
flowers 2:ful,haar,malligai
flowers 2 fun:botanical garden,rose garden
flowers 3:gajra,garland,hoovu,mallipoo,onam,phool,phul,poo kadai,pookalam,pookkal,poolu,poovu,puvvulu,پھول,फुलं,फुले,फूल,ফুল,ਫੁੱਲ,ફૂલ,ଫୁଲ,பூ,பூக்கள்,పువ్వులు,పూలు,ಹೂವು,പൂക്കൾ
flowers 3 fun:flower show
folder 1:report
folder 2:document,file,folder
folder 3:marksheet
frame 2:decor,frame,poster
frame 3:home decoration,interior,photo frame,room decoration,showpiece,wall paper
fries 2:chips,peri peri
fries 3:chilli potato,chilly potato,crisps,fish chips,fish n chips,fries,hash brown,honey chilli potato,lays,onion ring,potato chips,potato wedge,pringles
game 2:ground rent,turf
game 3:football,futsal,soccer,turf rent
garlic 2:adrak,garlic,ginger,inji,lasun
garlic 3:lahsun,lehsun,poondu,vellulli
gas 2:gas,png
gas 3:adani gas,bharatgas,cylinder,gas bill,hp gas,igl,indane,lpg,mahanagar gas,mgl,silinder,سلنڈر,گیس,गॅस,गैस,सिलिंडर,सिलेंडर,গ্যাস,সিলিন্ডার,ਗੈਸ,ਸਿਲੰਡਰ,ગેસ,સિલિન્ડર,ଗ୍ୟାସ,ସିଲିଣ୍ଡର,கேஸ்,சிலிண்டர்,గ్యాస్,సిలిండర్,ಗ್ಯಾಸ್,ಸಿಲಿಂಡರ್,ഗ്യാസ്,സിലിണ്ടർ
gas 3 groceries:gas lighter
gas 3 home:stove
gem 1:chain
gem 2:bangaram,bangdi,diamond,gahna,gold,nagai,silver,swarnam,thangam
gem 3:anklet,bangles,bracelet,chudi,dagine,earring,gajulu,gehne,giva,gold coin,goyna,jewellery,jewelry,jhumka,joyalukkas,maang tikka,mangalsutra,nagalu,necklace,nose pin,pendant,sona chandi,tanishq,valayal,zevar,زیور,गहने,दागिने,গয়না,ਗਹਿਣੇ,સોનું,ଗହଣା,நகை,నగలు,బంగారం,ಚಿನ್ನ,ആഭരണം,സ്വർണം
gem 3 health:piercing
gem 3 money:gold loan
gift 1:parisu
gift 2:bhet,key chain,keychain,present,sammanam,voucher
gift 3:bahumathi,bhetvastu,fathers day,fridge magnet,gift,goodie bag,hamper,souvenir,teachers day,tohfa,udugore,uphaar,تحفہ,उपहार,गिफ्ट,तोहफ़ा,तोहफा,भेटवस्तू,উপহার,ਤੋਹਫ਼ਾ,ਤੋਹਫਾ,ભેટ,ଉପହାର,பரிசு,బహుమతి,ಉಡುಗೊರೆ,സമ്മാനം
glasses 2:glasses
glasses 3:chashma,lenskart,optical,optician,power glass,reading glass,specs,spectacle,titan eye
globe 2:language
globe 3:duolingo,ielts,toefl
gola 3:bingsu,chuski,gola,kala khatta,kulfi,popsicle,slushie
golf 3:golf
grain 1:akki,wheat
grain 2:aata,ata,atta,bajra,besan,chaal,chaula,chawal,chokha,dalia,flour,jowar,maavu,mavu,millet,oats,ragi,rava,rawa,rice,sabudana,sooji,suji,چاول,चावल,চাল
grain 3:arisi,atta chakki,bag of rice,basmati,biryani rice,biyyam,cereal,chakki,corn flakes,cornflakes,dosa batter,flour mill,gehu,gehu pisai,gehun,godhumai,hittu,idli batter,idli dosa batter,idli rice,maida,moida,muesli,rice bag,sona masoori,sona masuri,tandul,آٹا,आटा,तांदूळ,ਆਟਾ,ਚੌਲ,ଚାଉଳ,அரிசி,బియ్యం,ಅಕ್ಕಿ,അരി
grapes 2:angoor,angur,draksha,grape
greens 1:greens,mint,patta
greens 2:bendakaya,bhindi,cabbage,cheera,coriander,kale,keerai,lettuce,methi,okra,palak,pudina,saag,soppu,spinach,vendakkai
greens 2 food:paan
greens 3:aakukura,cilantro,curry leaves,curry patta,dhaniya,kadi patta,karivepaku,karuveppilai,kothamalli,kothimbir,kothimeera,kothmir,kottambari,ladies finger,lady finger,patta gobi,ಸೊಪ್ಪು
greens 3 food:beeda,sarson da saag,sarson ka saag
groceries 1:samaan
groceries 2:kitchen items
groceries 3:cash and carry,hit spray,metro cash and carry,mosquito,ziplock
guitar 2:gig,sunburn
guitar 3:cold play,concert,guitar,jam room,jamming,live band,lollapalooza,music festival
gym 2:exercise
gym 3:boot camp,creatine,crossfit,cult,cult pass,cultfit,dumbbell,exercise bike,fitness,gym,healthkart,muscleblaze,personal training,preworkout,protein,skipping rope,trainer,treadmill,whey,workout,zumba
haircut 2:baal
haircut 3:barber,chul kata,haircut,hairdresser,hajamat,mudi vettu,नाई,नाऊ,बाल कटवाए,हजामत,முடி வெட்டு,മുടി വെട്ട്
hammer 3:carpenter,hammer
handbag 2:bag,sling
handbag 3:charles and keith,handbag,tote
hat 3:hat
headphones 2:bluetooth,buds
headphones 3:air pod,airdopes,airpod,ear phone,earbud,earphone,head phone,headphone,headset,neckband,rockerz
headphones 3 bills:audible,kuku fm
health 1:electral,maatre,meftal,syrup
health 2:ache,apollo,calcium,capsule,dard,eno,goli,gulika,med,medical,pain,tablet
health 3:1mg,adult diaper,allergy,antibiotic,aushadh,balm,cetirizine,chemist,combiflam,condom,contraceptive,cough,crocin,cvs,dava,dawa,dawai,diamox,digene,dolo,fish oil,food poisoning,gas tablet,headache,hearing aid,hearing aids,hot water bag,inhaler,ipill,khansi,maathirai,mandulu,marundhu,marundhu kadai,marunnu,medication,medicine,medplus,moov,multivitamin,netmeds,ointment,omega 3,ors,oshudh,oushadha,painkiller,paracetamol,pet dard,pharma,pharmacy,pharmeasy,pill,prescription,sar dard,strepsils,sugar tablet,supplement,tylenol,vicks,vitamin,volini,walgreens,zukaam,دوا,औषध,औषधे,दवा,दवाई,ওষুধ,ঔষধ,ਦਵਾਈ,દવા,ଔଷଧ,மருந்து,மாத்திரை,మందుల,మందులు,ಔಷಧಿ,ಮಾತ್ರೆ,ഗുളിക,മരുന്ന്
heart 2:counselling,echo,heart,wellness
heart 3:bp,cardiologist,dietician,ecg,nutritionist,psychologist,therapist,therapy
heels 3:heel
helicopter 3:heli,helicopter
herb 2:herbal
herb 3:ashwagandha,ayurveda,chyawanprash,homeo,homeopathy
herb 3 gifts:henna,mehendi
honey 1:gud,jam
honey 2:gur,honey,jaggery
honey 3:bellam
horse 2:race course
horse 2 transport:mule
horse 3:horse
horse 3 transport:pony,tonga
hospital 2:maternity,operation
hospital 3:aashupathri,aaspathiri,aasupatri,aspatal,aspatre,baby delivery,chemo,dialysis,emergency room,haspatal,hospital,hospitalisation,icu,ivf,maruthuvamanai,normal delivery,nursing home,opd,surgery,urgent care,ہسپتال,अस्पताल,दवाखाना,হাসপাতাল,ਹਸਪਤਾਲ,હોસ્પિટલ,ଡାକ୍ତରଖାନା,ஆஸ்பத்திரி,மருத்துவமனை,ఆసుపత్రి,ಆಸ್ಪತ್ರೆ,ആശുപത്രി
hotdog 3:corn dog,hot dog,hotdog,sausage
hotel 1:check out
hotel 2:hotel,hotl,htl,hyatt,ibis,inn,marriott,novotel,oberoi,radisson,suite,taj,ہوٹل,हॉटेल,होटल,হোটেল,ਹੋਟਲ,હોટલ,ହୋଟେଲ,ஹோட்டல்,హోటల్,ಹೋಟೆಲ್,ഹോട്ടൽ
hotel 3:agoda,booking com,city tax,early check in,fabhotel,ginger hotel,hotel rent,hotel room,hotel stay,late checkout,lemon tree,lodge,oyo,tourist tax,treebo
hut 2:beach house,hut
hut 3:tree house,treehouse,water villa
icecream 2:butterscotch,naturals,vanilla
icecream 3:amul parlour,baskin robbins,ben and jerrys,cold stone,corner house,cream stone,dairy queen,froyo,gelato,haagen dazs,havmor,ibaco,ice cream,ice cream parlour,icecream,icecream parlour,kwality walls,mastani,mcflurry,nirulas,sundae
idcard 1:registration
idcard 2:dl,rc
idcard 3:aadhaar,aadhar,adhar,dmv,driving licence,driving license,emirates id,esevai,id card,license,llr,mee seva,meeseva,noc,pan card,pancard,police verification,ration card,rc book,rto,voter card,voter id
injection 3:botox,dog bite,flu shot,injection,insulin,rabies,teeka,tetanus,tika,vaccination,vaccine
insurance 1:premium
insurance 2:third party
insurance 3:auto insurance,beema,bike insurance,bima,car insurance,hdfc ergo,hdfc life,health insurance,icici lombard,insurance,lic,medical insurance,mediclaim,sbi life,star health,term plan,travel insurance,vima,बीमा
internet 1:app
internet 2:cyber cafe,google,icloud,net cafe
internet 3:aws,cloud storage,domain,dropbox,godaddy,google one,hosting,internet,server,vpn,website
island 1:island
island 3:island hopping
jar 1:oil,tel
jar 2:avakaya,chutney,enne,lonche,mayo,mayonnaise,oorugai,sauce,tamarind,तेल
jar 2 home:container
jar 3:achar,ennai,loncha,nune,pickle,uppinakai,uppinakayi,velichenna,vinegar,yennai,yenne
jeans 1:cargo,levi,track
jeans 2:belt
jeans 3:denim,jack and jones,jeans,jogger,legging,levis,palazzo,pant,pyjama,trackpant,trouser
joystick 2:arcade
joystick 3:smaaash,timezone
juice 2:ganne
juice 3:apple juice,frooti,ganne ka ras,juice,juice centre,juice parlour,kabbina haalu,maaza,mango juice,minute maid,mosambi juice,orange juice,paper boat,pineapple juice,sugar cane,sugarcane,tropicana,usacha ras,watermelon juice
key 2:air bnb
key 2 fun:locker
key 2 home:chaabi,chabi,key
key 3:early checkin,late check out,pool villa,stayvista,villa rent,vrbo
key 3 transport:bike key,car key
keyboard 3:keyboard
kick 3:kick scooter,lime scooter,segway
kite 2:manjha
kite 3:gaalipatam,kite,patang,પતંગ
kite 3 gifts:sankranti,uttarayan
kurta 1:top
kurta 3:biba,blouse,chudidar,chudithar,churidar,fabindia,kurta,kurti,ladies suit,manyavar,salwar,sherwani,sherwani rent
lab 2:lab
lab 3:diagnostic,lab test,medical test,pathlab,pathology,prega news,stool test,thyrocare,thyroid,urine
ladder 3:ladder
lantern 2:decoration,kandil
lantern 3:diwali light,fairy light,lantern,string light
lantern 3 home:serial light
laptop 2:dell
laptop 2 education:hackathon
laptop 3:laptop,lenovo,macbook
laptop 3 education:coding,online class,webinar
laptop 3 home:laptop repair
law 2:agreement
law 3:advocate,affidavit,apostille,attestation,court case,court marriage,lawyer,legal,marriage certificate,notary,plot registry,registration charges,registry,stamp duty,stamp paper,vakeel,vakil
lemon 1:lime
lemon 2:elumichai,lebu,lemon,limbu,naranga,nimbu,nimmakaya
lemon 3:neembu
lemon 3 food:lemon juice,lemonade
lipstick 2:bindi,tira,ulta
lipstick 2 health:lash,nail
lipstick 3:cosmetic,eyeliner,gorintaku,lakme,lip balm,lipstick,makeup,marudhani,nail paint,nail polish,nykaa,sephora
lipstick 3 health:mani pedi,manicure,nail art,pedicure
lock 2 money:locker rent
lock 3 bills:antivirus
locomotive 3 fun:toy train
lollipop 3:lollipop
lotion 1 health:bleach
lotion 2:conditioner,deo,hair oil,lotion,shampoo
lotion 2 health:detan,minimalist,skin
lotion 3:body spray,body wash,deodorant,dettol,face wash,facewash,hand wash,handwash,head and shoulders,moisturizer,nivea,odomos,rose water,sanitizer,shower gel,sunscreen
lotion 3 health:bath and body works,body shop,cetaphil,dot and key,face cream,face pack,facial,hydrafacial,ittar,mamaearth,perfume,serum,skincare,vaseline
lotion 3 shopping:attar
mall 2:mall
mall 3:inorbit,mall of the emirates,marketcity
mango 2:aam,alphonso,hapus,mamidi,mampazham,mango
mango 3:maangai,mambazham,mavina hannu,आम
mango 3 food:aam ras,aamras
map 1:bridge,point,tourist
map 2:getyourguide,guide,klook,light house,tower
map 3:city tour,guide fee,guide tip,sight seeing,sightseeing,site seeing,walking tour
meat 1:kozhi
meat 2:chicken,fresh to home,freshtohome,ham,irachi,lamb,licious,mamsam,meat,murga,mutton,tendercuts,मटण,मटन,ਮੀਟ,மட்டன்,మటన్,ಮಟನ್,മട്ടൻ
meat 3:aattu kari,butcher,chicken curry cut,curry cut,erachi,kari kadai,maamsa,mutton curry cut,گوشت,মাংস,ମାଂସ,ഇറച്ചി
metro 1:metro station,tube
metro 2:bts,smart card,transit,travel card,underground
metro 3:dmrc,ez link,metro,metro card recharge,metro recharge,metrocard,monorail,mrt,nol,octopus card,oyster card,oyster top up,skytrain,subway pass,subway ride,subway ticket,suica
mic 2:mic,singing
mic 3:comedy,karaoke,stand up,standup
milk 1:amul,nandini
milk 2:aavin,country delight,curd,dahi,dairy,doi,doodh,dudh,haalu,milk,milma,mosaru,paal,paalu,palu,perugu,thairu,thayir,yogurt
milk 2 food:buttermilk
milk 3:amul gold,bournvita,dhudh,doodhwala,dudhwala,fresh cream,halu,horlicks,milk booth,milk centre,milk parlour,milk subscription,milkman,paala,دودھ,دہی,दही,दूध,দই,দুধ,ਦਹੀਂ,ਦੁੱਧ,દહીં,દૂધ,କ୍ଷୀର,ଦହି,தயிர்,பால்,పాలు,పెరుగు,ಮೊಸರು,ಹಾಲು,തൈര്,പാൽ
milk 3 food:badam milk,butter milk,chaach,chaas,lassi,majjiga,mango lassi,mattha,moru,neer mor,raita,rose milk,taak,thandai,ਲੱਸੀ,છાશ
minibus 2:force traveller,omni,tempo traveler,tempo traveller,traveller,tt
minibus 3:12 seater,17 seater,airport shuttle,campervan,caravan,hotel shuttle,mini bus,minibus,minivan,office shuttle,shuttle service,tempo rent,traveller rent,urbania,van
minibus 3 education:school van,van fee
mirror 2:mirror
mirror 3:dressing table
mosque 2:dargah,masjid,mosque,ramzan
mosque 3:bakrid,eid,qurbani,ramadan,عید,مسجد,ঈদ
mosque 3 stay:hajj,umrah
motorbike 2:bullet,enfield,helmet,ktm,pulsar,riding,బండి
motorbike 3:bullet rent,enfield rent,motor bike,motor cycle,motorbike,motorcycle,royal brothers
motorbike 3 fun:bike race
motorbike 3 money:bike emi,bike loan
mountain 1:mountain
mountain 2:viewpoint
mountain 3:hill station
mouse 3:mouse
movie 2:book my show,bookmyshow,multiplex,padam,படம்
movie 2 food:popcorn
movie 3:box office,cinema,cinepolis,gold class,imax,inox,movie,night show,pikchar,pvr,sinima,فلم,चित्रपट,फ़िल्म,फिल्म,मुवी,मूवी,मूवीज,मूव्ही,সিনেমা,ਫ਼ਿਲਮ,ਫਿਲਮ,ફિલ્મ,ସିନେମା,சினிமா,సినిమా,ಸಿನಿಮಾ,സിനിമ
movie 3 food:movie food,movie snack,pop corn
museum 2:art gallery,cave
museum 3:fort ticket,monument,museum,planetarium
mushroom 2:mushroom
music 2:bhajan,dance,dj,gaane,kirtan,music,paattu
music 3:apple music,gaana,jiosaavn,saavn,spotify,wynk,youtube music
music 3 bills:amazon music,yt music
news 1:paper
news 2:patrika
news 3:akhbaar,magazine,اخبار,अखबार
news 3 bills:news paper,newspaper,paper bill,paper wala,paperwala,the hindu,times of india
noodles 2:korean,schezwan,semiya,sezwan
noodles 2 groceries:vermicelli
noodles 3:burma burma,chaumin,chinese,chop suey,chopsuey,chow mein,chowmein,hakka,idiyappam,khao suey,khow suey,laksa,laphing,maggi,mainland china,mee goreng,noodle,pad thai,pan asian,panda express,pho,ramen,ramyun,samyang,sevai,thukpa,udon,vietnamese,wai wai,wok,wow china,yippee
notebook 1:khata
notebook 2:diary,notes
notebook 3:chart paper,graph sheet,graph sheets,lab record,notebook,practical file,record book,record note,कापी,कॉपी
nuts 2:akhrot,almond,badam,cashew,dates,dry fruit,dryfruit,groundnut,kaju,khajoor,khajur,kishmish,makhana,mundhiri,nuts,peanut,peanut butter,pista,raisin,walnut
nuts 3:anjeer,chia seeds,dry fruits,jeedipappu,kappalandi,khubani,moongfali,mungfali,pallilu,shengdana,verkadalai
office 1:office
office 3:co working,conference room,coworking,daftar,meeting room,office rent,wework
onion 2:kanda,onion,ulli
onion 3:dungri,eerulli,peyaj,piyaz,pyaaz,pyaj,pyaz,savala,ulligadda,ullipaya,ullipayalu,vengayam,پیاز,कांदा,कांदे,प्याज,পেঁয়াজ,ડુંગળી,ପିଆଜ,வெங்காயம்,ఉల్లిపాయలు,ಈರುಳ್ಳಿ,ഉള്ളി
onion 3 food:onion rings
orange 2:mausambi,mosambi,orange,santra,sathukudi
orange 3:kamala lebu,komola lebu
package 1:bag of,cod,online,order,packing,parcel
package 1 home:storage
package 2:amazon,cash on delivery,delivery charge,delivery fee,ebay,etsy,flipkart,meesho,olx,shopee,snapdeal,tata cliq,temu
package 3:bubble wrap
paella 1:fry,kadai
paella 1 home:pan
paella 2:karahi,manthi
paella 3:chicken fried rice,chicken karahi,chicken mandi,chicken rice,chili paneer,chilli paneer,chilly paneer,egg fried rice,egg rice,fried rice,kadai chicken,kadai paneer,kadhai chicken,kadhai paneer,karahi paneer,kuzhimanthi,mutton mandi,nasi goreng,paella,palav,paneer chilli,pulao,schezwan rice,sizzler,veg rice
paella 3 home:dosa tawa,frying pan
paid 1:amazon pay,apple pay,balance,contri,contribute,contribution,contro,google pay,gpay,hisaab,hisab,paid,payment,paytm,phone pe,phonepe,share,upi,vapas,wapas
paid 2:dhaar,kadan,owe,refund,reimbursement,repaid,repayment,settle,settlement,udhar,ধার,கடன்,అప్పు,ಸಾಲ,കടം
paid 3:borrow,borrowed,hisaab kitaab,hisab kitab,lend,lent,udhaar,udhaari,udhari,ادھار,उधार,ਉਧਾਰ,ઉધાર
paint 2:paint,painting
paint 3:house painting,paint brush,painter,putai,safedi,wallpaper,white wash,whitewash
paraglide 2:adventure
paraglide 3:bungee,hot air balloon,para sailing,paragliding,parasailing,sky diving,skydiving
parking 3:car park,carpark,parking,parking rent,valet
passport 2:permit
passport 3:h1b,ilp,immigration,inner line permit,passport,schengen,tatkal passport,vfs,visa,वीज़ा,वीजा
passport 3 shopping:passport cover
pen 2:marker
pen 3:pen
pencil 2:fevicol,glue
pencil 3:cello tape,eraser,geometry box,pencil,sharpener,stationeries,stationery
pet 2:animal
pet 3:animal hospital,heads up for tails,pet,pet clinic,pet doctor,pet grooming,pet hospital,royal canin,supertails,vet,veterinary,vetinary
petrol 1:bunk
petrol 2:gas pump,gas station,jerry can,shell
petrol 3:adnoc,car gas,cng,cng gas,deisel,diesel,enoc,feul,fuel,full tank,gas for car,gas money,gasoline,indian oil,petrl,petrol,petroleum,ptrl,road trip gas,tank full,trip gas,پٹرول,डीजल,पेट्रोल,পেট্রোল,ਪੈਟਰੋਲ,પેટ્રોલ,ପେଟ୍ରୋଲ,டீசல்,பெட்ரோல்,పెట్రోల్,ಪೆಟ್ರೋಲ್,പെട്രോൾ
phone 1 shopping:case,cover
phone 2:at t,att,mobile,phone,prepaid,recharge,top up,topup,vi,موبائل,फ़ोन,फोन,मोबाइल,মোবাইল,ਫ਼ੋਨ,ਫੋਨ,ਮੋਬਾਈਲ,ફોન,મોબાઈલ,ମୋବାଇଲ,மொபைல்,మొబైల్,ಮೊಬೈಲ್,മൊബൈൽ
phone 2 shopping:one plus,pixel,samsung
phone 3:airtel,bsnl,esim,etisalat,jio,mobile bill,mobile phone bill,mobile phone recharge,phone bill,postpaid,rchrg,rechrge,sim,simcard,verizon,vodafone,vodaphone,ریچارج,रिचार्ज,রিচার্জ,ਰੀਚਾਰਜ,રિચાર્જ,ରିଚାର୍ଜ,ரீசார்ஜ்,రీచార్జ్,రీఛార్జ్,ರೀಚಾರ್ಜ್,റീചാർജ്
phone 3 home:mobile repair,phone repair,screen replacement
phone 3 shopping:back cover,ipad,iphone,mobile case,mobile cover,mobile phone,new mobile,new phone,oneplus,oppo,phone case,phone cover,phone stand,realme,redmi,screen guard,screen protector,second hand mobile,second hand phone,smartphone,temper glass,tempered glass,vivo,xiaomi
piano 3:piano
pie 2:tart
pie 3:apple pie,dilpasand,kachauri,kachori,kochuri,pie,quiche
pineapple 2:ananas,pine apple,pineapple
pingpong 3:pickle ball,ping pong,table tennis,tt ball,tt balls,tt bat,tt coaching,tt court,tt match,tt practice,tt racket,tt table
pizza 2:extra cheese,margerita
pizza 3:cheese burst,domino,farmhouse pizza,la pinoz,lapinoz,little caesars,margarita pizza,margherita,onesta,oven story,papa johns,pepperoni,pitcha,pitja,pitsa,pitza,piza,pizza,pizza hut,pizzeria,smokin joes
plant 1:garden,maali,mali
plant 2:gamla,nursery
plant 2 fun:tea garden
plant 3:flower pot,gardener,gardening,khaad,paudhe,plant
plug 2 groceries:all out
plug 2 home:dryer,electrical,extension,fan,grinder,heater,iron,mixer,oven,plug,switch,wire
plug 3 groceries:good knight,goodknight
plug 3 home:air fryer,air purifier,airfryer,appliance,blender,chimney,dishwasher,electrician,electrition,extension board,extension cord,immersion rod,induction,iron box,juicer,microwave,mixie,roti maker,socket,stabilizer,toaster,washing machine,wiring
plug 3 shopping:adapter,charger,charging cable,data cable,type c,usb,usb cable
plunger 2:pipe
plunger 3:drain,drainage,leak,leakage,nal wala,plumber,plumbing,sink
pool 2:pool
pool 3:billiards,pool table,snooker
post 1:post
post 2:letter,shipping,stamp
post 3:aramex,blue dart,bluedart,courier,daak,delhivery,dhl,dtdc,fedex,post office,postage,speed post,speedpost,usps
pot 1:ranna
pot 2:aduge,dalma,halim,kadhi,kanji,kimchi,samayal,tadka,vanta
pot 2 home:bhandi,বাসন
pot 3:chicken handi,chicken soup,cholar dal,daal makhani,dal dhokli,dal fry,dal khichdi,dal makhani,dal makhni,dal pakwan,dal roti,dal tadka,fondue,haidilao,haleem,home chef,hot pot,hotpot,khichdi,khichuri,kichadi,manchow,miso,moong dal khichdi,mutton paya,nihari,pappu charu,potluck,private chef,rasam,sabudana khichdi,sambar,soup,stew,tarka dal,tom yum,tomato soup,tteokbokki,ulavacharu,varan bhaat,yakhni
pot 3 education:cooking class
pot 3 home:cook,cooker,idli maker,khana banane wala,khana banane wali,kitchen item,kitchen stuff,rasoiya,rice cooker,vanta manishi,vessel
potato 2:aaloo,aalu,aloo,alu,batata,kappa,potato,sweet potato
potato 3:aalugadde,aloogadde,alugadda,bangaladumpa,shakarkandi,urulai,urulaikizhangu,آلو,आलू,बटाटे,আলু,ਆਲੂ,બટાકા,ଆଳୁ,బంగాళాదుంపలు
power 1:batti,bidyut,current,energy,light
power 2:adani,electric,meter,power,torrent
power 2 home:lamp
power 3:apcpdcl,apdcl,apepdcl,apspdcl,avvnl,bescom,bijlee,bijli,bses,cesc,crnt bill,cspdcl,current bil,current bill,dewa,dgvcl,dhbvn,eb,eb bill,elec,electricity,geb,gescom,hescom,hpseb,hydro,jbvnl,jpdcl,jvvnl,karentu,keb,kesco,kpdcl,kseb,light bill,mahavitaran,mepdcl,mescom,meter recharge,mgvcl,min kattanam,minsaram,mpeb,mppkvvcl,mseb,msedcl,mspdcl,nbpdcl,npcl,pge,pgvcl,pspcl,pvvnl,sbpdcl,tangedco,tgnpdcl,tgspdcl,tneb,tnpdcl,tpcodl,tpddl,tpnodl,tpsodl,tpwodl,tsecl,tsnpdcl,tsspdcl,ugvcl,uhbvn,upcl,uppcl,vaidyuthi,veej,vidyut,vij bill,wbsedcl,بجلی,बिजली,लाईट बिल,वीज,वीजबिल,কারেন্ট,বিদ্যুৎ,ਬਿਜਲੀ,લાઈટ બિલ,વીજળી,ବିଜୁଳି,ବିଦ୍ୟୁତ,கரண்ட்,மின் கட்டணம்,மின்சார,மின்சாரம்,కరెంటు,కరెంట్,ಕರೆಂಟ್,ವಿದ್ಯುತ್,കറണ്ട്,കറന്റ്,വൈദ്യുതി
power 3 home:bulb,tube light,tubelight
pram 3:baby clothes,baby monitor,car seat,cradle,high chair,pram,stroller
prawns 2:chemmeen,chingri,jhinga,kolambi
prawns 3:balchao,butter garlic prawn,calamari,prawn curry,prawn fry,prawn masala,sea food,seafood,tempura
pray 2:funeral,gurudwara,prayer,thanksgiving
pray 3:guru nanak,ਗੁਰਦੁਆਰਾ
pretzel 2:boondi,mixture,nimki,papdi
pretzel 3:aloo bhujia,auntie annes,bakarwadi,banana chips,bhujia,bikaji,chakli,chakna,chanachur,cheese ball,chitale bandhu,chivda,dal moth,diwali snack,fafda,faral,gathiya,imarti,jalebi,jangiri,janthikalu,jilapi,kodubale,kurkure,mathri,murukku,namak para,namak pare,namkin,nippattu,norukku,pretzel,ribbon pakoda,sakinalu,sev,thattai,नमकीन,ફરસાણ
print 2:printing
print 3:a4 paper,a4 sheet,binding,lamination,photo copy,photocopy,print,printout,visiting card,xerox,xeroxes,zerox
print 3 shopping:printer
purse 2:clutch,wallet
purse 3:card holder,purse
puzzle 2:quiz
puzzle 3:escape room,mystery room,puzzle
rabbit 3:rabbit
radio 2:alexa
radio 3:echo dot,jbl,music system,radio,soundbar,speaker,speaker rent
razor 1:trim,trimming
razor 2:wax
razor 3:beard,daadhi,razor,shave,shaving,trimmer,veet,waxing
razor 3 groceries:gillette
rent 1:bhada,bhara,deposit,house,owner,rental
rent 2:adde,baadige,badige,kiraya,lease,rent,room advance,vaadagai,vadagai,vadaka,کرایہ,किराया,भाडं,भाडे,ভাড়া,ਕਿਰਾਇਆ,ભાડું,ଭଡ଼ା,வாடகை,అద్దె,ಬಾಡಿಗೆ,വാടക
rent 3:bari bhara,barir bhara,basha bhara,broker,brokerage,flat advance,ghar bhada,ghar bhade,ghara bhada,ghor bhara,home emi,home loan,house advance,house rent,house rnt,houserent,kiraydar,landlord,makaan malik,makan malik,mortgage,rent agreement,rent and electricity,rent eb,rent electricity,rent utilities,rental agreement,rnt,rnt share,room rent,roomrent,घर भाडे,ঘর ভাড়া,ઘર ભાડું,ଘର ଭଡ଼ା
repair 1:installation,service
repair 2:urban clap,urban company,urbanclap,urbancompany
repair 3:bijli mistri,bijli wala,durusti,marammat,technician,मरम्मत
ribbon 2:ribbon
ribbon 3:gift wrap,rakhi,raksha bandhan,rakshabandhan,wrapping paper
rice 1:bhaat,pongal
rice 2:annam,choru,puttu,saadam,soru,ভাত
rice 3:avalakki,bibimbap,bisi bele bath,bisibele bath,chitranna,coconut rice,curd rice,dahi chawal,ghee rice,jeera rice,khara bath,lemon rice,mach bhat,mangsho bhaat,mosaranna,nasi lemak,pakhala,poha,pohe,pulihora,puliyodharai,puliyogare,rice bath,rice bowl,risotto,thayir saadam,thayir sadam,tomato bath,tomato rice,upma,uppittu,vangi bath,ven pongal,भात,ભાત,ଭାତ,అన్నం,ಅನ್ನ,ചോറ്
ring 1 gifts:ring ceremony
ring 2:ring
ring 3:angoothi,anguthi,bluestone,caratlane,engagement ring,wedding ring
ring 3 gifts:mangni,nichayathartham,nischitartham,sagaai,sakharpuda
road 1:highway,road trip
road 2:expressway,salik,state tax
road 3:border tax,ez pass,ezpass,fast tag,fastag,fastag recharge,green tax,road tax,state permit,toll,toll naka,toll plaza,toll tax,vignette
roll 2:frankie,roll
roll 3:burrito,chicken roll,chipotle,egg chicken roll,egg roll,faasos,kathi roll,paneer roll,spring roll,veg roll
rose 2:gulab,rose
rose 3:valentine,vday
rose 3 fun:date night
sailboat 3 fun:sailing,yacht
salad 3:fruit chaat,fruit chat,healthy food,salad
salt 1:chini,salt
salt 2:namak,sakkarai,sakkare,shakkar,sugar,uppu
salt 3:baking soda,cheeni,panchadara,sakhar,चीनी,नमक,साखर,চিনি
sandals 3:jutti,sandal
sandwich 2:subway,toastie,toasties
sandwich 3:banh mi,cheese sandwich,club sandwich,foot long,panera,panini,pret a manger,sandwich
sari 2:banarasi,bridal,nalli,pattu,saari,silk
sari 3:choli,dhoti,kanjivaram,lehenga,lungi,mundu,pothys,pudavai,saree,sari,seere,veshti,ساڑھی,साड़ी,साडी,শাড়ি,સાડી,ଶାଢ଼ୀ,புடவை,చీర,ಸೀರೆ,സാരി
scarf 2:muffler,stole
scarf 3:chunni,dupatta,glove,hijab,scarf,shawl
school 1:shala
school 2:admission,college,school,uni
school 3:college fee,iskool,kindergarten,lkg,madarsa,nursery fee,pallikoodam,pathshala,playschool,preschool,school fee,sem,semester,term fee,ukg,university,اسکول,سکول,शाळा,स्कूल,স্কুল,ਸਕੂਲ,શાળા,સ્કૂલ,ସ୍କୁଲ,பள்ளி,ஸ்கூல்,బడి,స్కూల్,ಶಾಲೆ,സ്കൂൾ
science 2:science
science 3:chemistry,lab coat
scissors 3:eyebrow,nail cutter,threading
screwdriver 2:fitting
screwdriver 3:screw,screw driver,screwdriver
shagun 2:envelope
shagun 3:chadivimpulu,chandlo,eidi,kaineetam,kaineettam,lifaafa,lifafa,moi,moi panam,muh dikhai,shagun,vishu kaineettam,عیدی,ਸ਼ਗਨ
ship 2:jahaz
ship 3:cruise,dhow,ship
ship 3 stay:boat house,houseboat
shirt 1:raymond
shirt 2:blackberrys,formal,snitch,suit,tie
shirt 3:allen solly,louis philippe,office wear,peter england,rare rabbit,shirt,suit rent,van heusen,wedding suit
shirt 3 education:uniform
shirt 3 home:dhobi,dry clean,dry cleaning,dry wash,dryclean,hanger,ironing,istri,press wala
shoes 2:trainers
shoes 3:adidas,converse,footwear,joota,juta,juto,jutte,new balance,nike,puma,reebok,shoe,shoe repair,skechers,sneaker,جوتے,जूते,জুতো,ਜੁੱਤੀ,ଜୋତା
shoes 3 home:shoe rack
shopping 2:carry bag,duty free,kharedi
shopping 3:kena kata,kharidari,magnet
shorts 1:short
shorts 3:shorts
shower 2:shower
shower 3:geyser,water heater
shrimp 2:eral,prawn,royyalu,shrimp
shrimp 3:jheenga
signal 1:data
signal 2:4g,5g
signal 3:airalo,dongle,hotspot,net pack,roaming
skateboard 3:skateboard
skates 3:ice rink,skating
skewers 2:boti,chaap,grill,platter,starters
skewers 2 groceries:charcoal
skewers 3:bademiya,barbecue,barbeque,bbq,chicken tikka,galouti,kabab,kebab,malai chaap,paneer tikka,peter cat,satay,sekuwa,soya chaap,tikka,yakitori
skis 3:ski,skiing
slippers 3:chappal,cheppulu,cheruppu,croc,flip flop,seruppu,slipper,چپل,चप्पल,ਚੱਪਲ,ચંપલ,செருப்பு,చెప్పులు,ಚಪ್ಪಲಿ,ചെരുപ്പ്
smoke 2:pan shop
smoke 3:beedi,bidi,biri,cigret,gold flake,paan masala,pan masala,rolling paper,sigret,sutta,tambaku,सिगरेट
smoke 3 fun:hookah,sheesha
snowman 2:snow
snowman 3:snow scooter
soap 2:ariel,dove,sabbu,softener,tide
soap 3:detergent,lifebuoy,sabun,soap,surf excel,washing liquid,washing powder,साबुन
soap 3 home:clothes wash,dhulai,washing clothes
socks 3:bra,innerwear,jockey,lingerie,sock,undergarment,underwear,zivame
soda 1:thanda
soda 2:dew,mixers,sting,thumbs up
soda 3:7 up,7up,appy fizz,campa,cocacola,coke,cola,cold drink,colddrink,energy drink,fanta,fresh lime,ice tea,iced tea,icetea,lemon soda,limca,lime soda,mirinda,mountain dew,paneer soda,pepsi,red bull,redbull,soda,soft drink,sprite,thums up,thumsup,tonic water
soda 3 groceries:disposable glass,paper glass,plastic cup,plastic glass
sofa 2:ikea,living room,rack
sofa 3:almari,almirah,bean bag,bistar,bister,cabinet,carpet,couch,cupboard,cushion,furlenco,furniture,pepperfry,rentomojo,rug,shelf,shelves,sofa,urban ladder,wardrobe,बिस्तर
softice 2:cone,magnum
softice 3:choco bar,chocobar,cornetto,frozen yogurt,soft serve,softie,softy
spaghetti 2:continental,italian
spaghetti 3:alfredo,gnocchi,lasagna,mac and cheese,mac n cheese,macaroni,olive garden,pasta,penne,spaghetti
speedboat 2:boat
speedboat 2 fun:dolphin
speedboat 3:boat rent,boat ticket,speedboat
speedboat 3 fun:banana boat,banana ride,boat ride,boating,bumper ride,jet ski,jetski,speed boat
spent 1:cancellation,charges,extra
spent 1 other:chelavu,kharch,kharcha,kharche,kharcho,kharchu,kharchulu,khorcha,khoroch,selavu,خرچہ,खर्च,खर्चा,খরচ,ਖਰਚਾ,ਖ਼ਰਚਾ,ખર્ચ,ଖର୍ଚ୍ଚ,செலவு,ఖర్చు,ఖర్చులు,ಖರ್ಚು,ചെലവ്
spent 2:cancellation charge,damage,fine,late payment,platform fee,police
spent 3:challan,jurmana,late fee,overspeeding,penalties,penalty,speeding,traffic fine,traffic police
spent 3 transport:helmet fine,parking fine,speeding ticket,traffic ticket
sponge 2:sponge
sponge 3:bathroom cleaner,cleaning items,cleaning stuff,cleaning supplies,dish wash,dishwash,floor cleaner,lizol,phenyl,scotch brite,scotchbrite,scrub pad,scrubber,vim,vim bar
stadium 2:match,stadium,vs
stadium 3:hockey,kabaddi,world cup
stay 1:kamra
stay 2:backpacker,extra person,hostel,room,viduthi
stay 2 home:bed,chadar,cot,pg,razai,takiya
stay 3:ac room,dorm,dormitory,extra bed,extra mattress,extra night,gostops,hosteller,hostelworld,night halt,zostel
stay 3 education:hostel fee,hostel fees
stay 3 home:bed sheet,bedsheet,blanket,comforter,gadda,hostel rent,kambal,mattress,palang,pillow,quilt,wakefit
steak 2:beef,kaleji,mutton chop,pork,ribs
steak 3:beef fry,mutton chukka,mutton fry,mutton sukka,schnitzel,smoked pork,steak,steakhouse
store 1:7 11,dokan,dukan,store,target
store 2:7 eleven,angadi,circle k,convenience store,corner shop,departmental store,dukaan,family mart,general store,indian store,mart,minimart,seven eleven,tuck shop
store 3:dinasi,kariyanu,karyana,kirana,kirana kottu,maligai,maligai kadai,mudi dokan,mudi khana,mudir dokan,palacharakku,petti kadai,provision,sarukulu,किराणा,किराना,মুদি,ਕਰਿਆਨਾ,કરિયાણા,કરિયાણું,மளிகை,కిరాణా
strawberry 2:berries,berry,blueberries,blueberry,cherries,cherry,strawberries,strawberry
sunglasses 1:shades
sunglasses 2:rayban
sunglasses 3:cooling glass,goggles,sunglasses
sunrise 1:river,sunset
sunrise 2:view point,water fall
sunrise 2 fun:falls entry,sunrise,sunset point,waterfall,waterfalls
surf 3:surfing,water activities,water activity,water sport,watersport
sushi 2:japanese
sushi 3:kimbap,onigiri,poke bowl,sashimi,sushi
suv 2:bolero,ertiga,gypsy,innova,scorpio,sumo,thar,xuv
suv 3:innova rent,jeep,suv,thar rent
suv 3 fun:atv,dune buggy,jeep safari,quad bike
swim 3:life jacket,pool entry,swim,swimming
swim 3 shopping:bikini,swimsuit
taco 2:chilis
taco 3:doritos,enchilada,fajita,mexican,nacho,quesadilla,taco,taco bell,tortilla
tag 1:coupon,discount,offer
tag 2:sale
takeoff 1:airport
takeoff 3:airport lounge,layover,lounge access
takeout 1:delivery
takeout 2:parcel charge,take away,take out,takeaway,takeout
takeout 3:deliveroo,dinner parcel,doordash,food parcel,foodpanda,grab food,grabfood,hotel parcel,just eat,lunch parcel,swiggy,talabat,uber eats,ubereats,zomato
tap 2:nal,nalka
tap 2 home:ro,tap
tap 3:drinking water
tap 3 home:aquaguard,water filter,water purifier
tea 2:cha,chaha,chay,chaya,kulhad,tapri
tea 3:amruttulya,butter tea,chaay,chaayos,chah,chai,chai pani,chai sutta,chai sutta bar,chaiwala,chaya kada,cutting chai,ginger tea,kahwa,lemon tea,masala chai,matcha,tea,tea kadai,teh tarik,theneer,yewale,چائے,चहा,चाय,চা,ਚਾਹ,ચા,ଚା,டீ,தேநீர்,చాయ్,టీ,ಚಹಾ,ಟೀ,ചായ
tea 3 fun:tea estate
tea 3 groceries:chai patti,tea bag,tea leaves,tea powder
teapot 2 home:flask
teapot 3:hi tea,high tea
teapot 3 home:kettle
teddy 2:teddy
teddy 3:bommalu,doll,hamleys,hot wheel,hot wheels,khilona,lego,remote car,toy,toy car,water gun,खिलौने
telephone 3:landline,telephone
temple 2:dakshina,darshan,gudi,idol,kovil,mandir,murti,pandit,prasad,temple,प्रसाद
temple 3:abhishekam,ambalam,derasar,devasthanam,koil,laddu gopal,ladoo gopal,panditji,prasadam,priest,shivratri,ttd,मंदिर,মন্দির,ਮੰਦਰ,મંદિર,ମନ୍ଦିର,கோயில்,கோவில்,గుడి,ದೇವಸ್ಥಾನ,അമ്പലം
temple 3 home:pooja room
temple 3 stay:char dham,chardham,pilgrimage
tennis 2:padel,squash
tennis 3:pickleball,tennis
tent 3:glamping,tent,tent rent
theatre 1:play
theatre 2:theater,theatre
theatre 3:broadway,drama,drama ticket,light and sound show,musical,naatak,natak,natakam
thermometer 3:bukhar,covid,dengue,fever,flu,heating pad,jwaram,kaaichal,malaria,thermometer,typhoid
thread 2:fabric,thread,zip
thread 3:alteration,darzi,embroidery,sewing,silai,stitching,tailor,tailoring,thaiyal
ticket 1:event,pass,tckt,tckts,tiket,tikets,tix,tkt,tkts
ticket 2:entrance,entry,ticket,ٹکٹ,टिकट,तिकीट,টিকিট,টিকেট,ਟਿਕਟ,ટિકિટ,ଟିକେଟ,டிக்கெட்,టికెట్,టిక్కెట్లు,ಟಿಕೆಟ್,ടിക്കറ്റ്
ticket 3:burj khalifa,comic con,eiffel tower,entry fee,haunted house,taj mahal,top of the world
tiger 2:national park
tiger 3:safari
tissue 1:pads
tissue 2:napkin,whisper,wipes
tissue 2 health:periods,sanitary
tissue 3:butter paper,cling film,cling wrap,foil,kitchen roll,kitchen towel,paper towel,sanitary pad,tampon,tissue,tissue roll,toilet paper,toilet paper roll,toilet roll
tissue 3 health:menstrual,sanitary napkin,sofy,stayfree
toilet 2:bathroom,sulabh,toilet,washroom
toilet 3:bath room,rest room
toilet 3 groceries:harpic,toilet cleaner
tomato 2:tamatar,thakkali,tomato
tomato 3:ketchup,टमाटर,தக்காளி,టమాటా,ಟೊಮೆಟೊ,തക്കാളി
toolbox 2:drill,tool
toolbox 3:hardware,mr diy,toolkit
toothbrush 1:paste
toothbrush 2:brush,floss
toothbrush 3:cotton bud,personal care,toiletry
toothbrush 3 groceries:colgate,listerine,mouthwash,toiletries,tooth brush,tooth paste,toothbrush,toothpaste
torch 3:torch
train 1:express,railway station,reservation,station,stn,train station
train 2:2nd ac,intercity,rel,sleeper
train 3:2 ac,2ac,3 ac,3ac,3rd ac,ac 3 tier,amtrak,chair car,confirmtkt,duronto,eurail,eurostar,express ticket,first class,garib rath,general ticket,irctc,jr pass,namo bharat,platform ticket,rac,rail,railgadi,railu,railway,rajdhani,rajdhani ticket,relgadi,second ac,second class,shatabdi,shinkansen,sleeper ticket,swiss pass,tatkal,theevandi,third ac,train,train ka kiraya,trainline,vande,vande bharat,ٹرین,ट्रेन,रेल,ট্রেন,ਟ੍ਰੇਨ,ਰੇਲਗੱਡੀ,ટ્રેન,ଟ୍ରେନ,ରେଳ,ரயில்,రైలు,ರೈಲು,ട്രെയിൻ
tram 1:local
tram 3:ac local,local ticket,local train,mmts,tram
trek 1:trail
trek 2:hike
trek 3:climbing,gear rent,hiking,indiahikes,trek,trek the himalayas,trekking,tth
trip 2 shopping:trolley
trip 2 transport:baggage,coolie,luggage
trip 3 shopping:american tourister,cabin bag,duffel bag,duffle bag,mokobara,safari bag,samsonite,suitcase,trolley bag
trip 3 transport:baggage fee,cloak room,cloakroom,clock room,luggage storage
trophy 1:run
trophy 2:award,league,prize
trophy 3:marathon,tournament,trophy
truck 1:shift
truck 2:loading,lorry,tempo
truck 3:chhota hathi,chota hathi,flat shifting,lalamove,movers and packers,packers,porter,swiggy genie,tata ace,towing,truck
truck 3 home:house shifting,movers,moving,packers and movers,packers movers,relocation,room shifting,shifting,shifting tempo,tempo for shifting,u haul,uhaul
tshirt 1:polo
tshirt 1 home:washing
tshirt 2:jersey
tshirt 3:baniyan,bewakoof,souled store,t shirt,tee,tracksuit,tshirt,uniqlo,vest
tshirt 3 family:kids clothes
tshirt 3 home:laundromat,laundry,tumbledry
tv 1:cable,disney
tv 2:aha,prime,youtube,yt
tv 3:amazon prime,apple tv,cable bill,cable charge,crunchyroll,d2h,dishtv,dth,fancode,hbo,hoichoi,hotstar,hulu,jio hotstar,jiohotstar,netflix,ott,set top box,setup box,sony liv,sonyliv,sun direct,sun nxt,sunnxt,tata play,tata sky,tatasky,tivi,tv,yt premium,zee5
tv 3 home:television,tv repair,tv stand
tv 3 shopping:home theatre,new tv,projector,projector rent,smart tv
umbrella 3:chata,chatri,chhata,chhatri,kudai,raincoat,umbrella
videogame 1:game
videogame 2:console,gaming,gaming cafe
videogame 3:bgmi,game recharge,nintendo,play station,playstation,ps4,ps5,ps5 rent,pubg,video game,xbox
volleyball 3:volleyball
waffle 3:waffle
watch 2:ghadi,watch
watch 3:apple watch,boat watch,casio,fastrack,fitbit,fitness band,smartwatch,titan,watch battery,watch repair
water 1:can,neelu,neer,neeru
water 1 food:bottle
water 2:jal,jol,paani,pani,thanni,vellam,water,پانی,कैन,पाणी,पानी,पानी का कैन,জল,পানি,ਪਾਣੀ,પાણી,ପାଣି,தண்ணீர்,నీళ్లు,నీళ్ళు,ನೀರು,വെള്ളം
water 3:bwssb,hmwssb,jal board,kudiyuva neeru,metro water,neellu,tanker,thanneer,thanni lorry,water bill,water can,water tax
water 3 food:aquafina,bisleri,bottle of water,kinley,mineral water,water bottle,water bottles
water 3 home:borewell,water motor,water pump,water tank
watermelon 2:kallangadi,kharbuja,melon,muskmelon,puchakaya,tarbooj,water melon,watermelon
watermelon 3:tarbooz,tarbuj
wedding 1:ceremony,lagan
wedding 2:bride,engagement,groom,kalyanam,lagna,marriage,nikah,pelli,reception,roka,sangeet,shaadi,thirumanam,vivah,wedding
wedding 3:bahaghara,biye,gaye holud,haldi ceremony,haldi function,haldi rasam,maduve,mandap,mandapam,mehndi,nikaah,valima,viah,vivaham,vyah,شادی,نکاح,लग्न,शादी,বিয়ে,ਵਿਆਹ,લગ્ન,ବାହାଘର,கல்யாணம்,திருமணம்,పెళ్లి,పెళ్ళి,ಮದುವೆ,കല്യാണം
wedding 3 money:marriage registration
wheel 2:alignment,brake,engine,garage,servicing,spare part,wheel
wheel 3:activa service,air filling,apollo tyre,auto parts,bike chain,bike maintenance,bike repair,bike service,brake oil,brake pad,car maintenance,car repair,car service,clutch plate,cycle repair,engine oil,flat tire,flat tyre,gomechanic,mobil oil,oil change,panchar,panchur,puncher,puncture,scooter repair,scooter service,scooty repair,scooty service,spark plug,stepney,tire,tyre
whisky 2:bourbon,peg,red label,scotch,shots
whisky 3:100 pipers,bacardi,baileys,black dog,black label,blenders pride,brandy,captain morgan,chivas,glenfiddich,glenlivet,imperial blue,jack daniels,jager,jagermeister,jameson,jim beam,johnnie walker,johnny walker,mcdowell,officers choice,old fashioned,old monk,royal challenge,royal stag,rum,saraayam,single malt,tequila,vat 69,whisky
wifi 1:net
wifi 2:act,fiber,fibre
wifi 3:airfiber,airtel fiber,asianet,broadband,comcast,excitel,fibernet,hathway,jio fiber,jiofiber,modem,net bill,router,starlink,wi fi,wifi,xfinity,इंटरनेट
window 1:glass
window 2:parda,parde,window
window 3:balcony net,bird net,curtain,mosquito net,pigeon net
wine 3:corkage,dinner date,gluhwein,sangria,sula,vineyard,wine,winery
wine 3 home:wine glass
wrap 2:pita,wrap
wrap 3:chicken shawarma,chicken wrap,doner,gyro,lebanese,shawarma
wrench 2 transport:mechanic
xmas 2:merry,santa
xmas 3:christmas,christmas light,x mas,xmas
xray 1:ray
xray 2:scan,scanning
xray 3:ct scan,endoscopy,mri,pet scan,sonography,ultrasound,x ray,xray
yarn 2:wool
yoga 1:champi
yoga 3:acupuncture,maalish,malish,massage,meditation,pilates,sauna,spa,yoga
~any 1:at home,at office,bhaiya,church street,night,place,sunday,super,vala,vali,waala,waali,wala,wale,wali,with family,with kids,والا,والی,والے,वाला,वाली,वाले,চার,ਵਾਲਾ,ਵਾਲੀ,ਵਾਲੇ,ચાર,વાળા,વાળી,ପରିବାର
~beauty 2:beauty,grooming
~beauty 3:beautician,green trends,parlour,salon
~booze 1:kallu,mandu,মদ,ମଦ
~booze 2:bar,bhang,happy hour,happy hours,minibar,shot,మందు
~booze 3:alcohol,bevco,booze,bottle shop,daaru,daru,feni,house party drink,izakaya,kallu shaap,kallu shappu,liquor,mandu party,pub,restobar,sarakku,sharaab,soju,tasmac,theka,toddy shop,vellamadi,दारू,शराब,ਦਾਰੂ,દારૂ,మద్యం,കള്ള്
~clothes 1:batte,jama
~clothes 2:cloth,fashion,hm,lifestyle,luga,thrift,trends,wear,zara,জামা
~clothes 3:ajio,battalu,clothes,clothing,colaba causeway,commercial street,eid shopping,fashion street,gariahat,garment,gym wear,h and m,h n m,hatibagan,jama kapor,kapda,kapde,kapra,linking road,lugapata,marks and spencer,myntra,old navy,outfit,pantaloons,poshak,primark,sarojini,sarojini nagar,sarojni,thuni,thuni kadai,tj maxx,uduppu,vasthram,wedding shopping,westside,zudio,کپڑے,कपड़ा,कपड़े,कपडे,কাপড়,জামাকাপড়,ਕਪੜੇ,ਕੱਪੜੇ,કપડા,ପୋଷାକ,துணி,బట్టలు,ಬಟ್ಟೆ,തുണി,വസ്ത്രം
~fee 1:charge
~fee 2:service fee
~festival 1:kolam,pooram,utsav
~festival 2:festival,gulal,habba,muggu,pandaga,toran
~festival 3:baisakhi,bathukamma,bhai phota,bihu,bonalu,chaturthi,chavithi,dahi handi,dandiya,dasara,dussehra,ganpati,garba,gudi padwa,haldi kumkum,holi,janmashtami,lohri,navami,navarathri,navratri,nimajjanam,nuakhai,pandal,pandigai,panduga,pichkari,poila boishakh,pongal celebration,pongal shopping,pujo,sajawat,thiruvizha,tyohar,ugadi,utsavam,visarjan,गणपती,त्योहार,सण,পুজো,ਲੋਹੜੀ,તહેવાર,નવરાત્રી,ପର୍ବ,பண்டிகை,పండుగ,ಹಬ್ಬ,ഉത്സവം,ഓണം
~fix 2:karigar,repair,repairing
~fix 3:handyman
~fruit 2:amrood,amrud,anar,chikoo,chiku,custard apple,fruit,guava,hannu,jackfruit,jamun,kathal,kiwi,litchi,lychee,papaya,papita,pazham,pear,phal,pomegranate,sapota,sitafal,sitaphal
~fruit 3:fal,fruits,hannugalu,pandlu,pazhangal,phol,پھل,फल,फळ,फळे,ফল,ਫਲ,ફળ,ଫଳ,பழங்கள்,பழமுதிர்,பழம்,పండ్లు,ಹಣ್ಣು,പഴം,പഴങ്ങൾ
~fun 1:activities,activity,fun,park,show,weekend
~fun 2:day out,entertainment,fest,outing,picnic,team outing
~gadget 1:smart
~gadget 2:accessory,sony
~gadget 3:apple store,best buy,croma,electronic,gadget,memory card,mobile accessory,reliance digital,vijay sales
~gift 1:retirement,surprise
~gift 2:anniv,anniversary,farewell
~gift 3:ferns and petals,ferns n petals,fnp,housewarming,send off
~groceries 1:bazaar,daily,haat,market,packet,powder,reliance,saman,santhai,spar
~groceries 2:bajar,bazar,big c,blinkit,carrefour,co op,coop,costco,dollar tree,dunzo,heb,instamart,lulu,pantry,patanjali,rashan,reliance smart,sams club,sauda,smart bazaar,walmart,zepto,سودا,বাজার,ବଜାର
~groceries 3:albert heijn,aldi,amazon fresh,asda,bbnow,big basket,bigbasket,blinkit order,blinkt,coles,costco trip,d mart,dmart,fairprice,flipkart minutes,food shopping,ghar ka samaan,ghar ka saman,groc,groceries,grocery,grocery shopping,grocry,grocs,grofers,hypermarket,ingredients,instacart,jio mart,jiomart,kroger,lidl,morrisons,natures basket,no frills,patel bros,patel brothers,ration,ratnadeep,reliance fresh,rewe,safeway,sainsburys,spencers,supermarket,swiggy instamart,tesco,trader joe,trader joes,vaansaman,walmart trip,whole foods,woolworths,راشن,राशन,ਰਾਸ਼ਨ,ସଉଦା,సరుకులు,ದಿನಸಿ,പലചരക്ക്
~hot 1:break
~house 1:flatmate,ghar,home,illu,inti,makaan,roommate,veedu,veettu,گھر,घर,বাড়ি,ਘਰ,ઘર,ଘର,வீடு,வீட்டு,ఇల్లు,ಮನೆ,വീട്,വീട്ടു
~house 2:common expense,household,বাসা
~kids 2:baccha,bachche,children,kid,kuttikal,kuzhandhai,makkalu,pillalu,بچے,बच्चे,বাচ্চা,ਬੱਚੇ,બાળકો,ପିଲା,குழந்தைகள்,పిల్లలు,ಮಕ್ಕಳು,കുട്ടികൾ
~kids 3:firstcry
~meal 1:bhavan,jaman,jevan,social
~meal 2:a2b,bhakshanam,bhandara,bhog,bistro,buffet,cafeteria,canteen,caterer,catering,christmas dinner,christmas lunch,cooked,dawat,dine,dineout,dining,dinner,dinnr,dinr,diwali dinner,dnr,eat,eatfit,eating out,eatsure,eazydiner,food,foood,fud,grubhub,hawker,hospitality,jamvanu,khaana,khabar,khaiba,khana,khane,khavanu,langar,lnch,lounge,luch,lunch,meal,pure veg,restaurant,resto,restraunt,restro,restuarant,resturent,sapadu,sehri,shack,supper,table reservation,treat,unavu,valentine day dinner,valentine dinner,valentines day dinner,valentines dinner,waiter,کھانا,खाना,खाने,जेवण,খাওয়া,খাবার,ਖਾਣਾ,જમવાનું,ભોજન,ଖାଇବା,உணவு,சாப்பாடு,తిండి,భోజనం,ಊಟ,ഊണ്,ഭക്ഷണം
~meal 3:airport food,anniversary dinner,bday dinner,bday lunch,bday treat,beach shack,bhojan,bhojanalay,bhojanam,bikanervala,birthday dinner,birthday lunch,birthday treat,bus food,client dinner,college canteen,daana paani,dabha,dana pani,dhaba,dinner at,dinner at hotel,dinner in hotel,dinner with,driver food,driver lunch,farewell dinner,farewell lunch,flight food,flight meal,food at,food at hotel,food court,food festival,food in hotel,food in train,foodcourt,highway dhaba,homestay food,hospital canteen,hospital food,hotel dinner,hotel food,hotel lunch,hotel saravana bhavan,house party food,iftar,khana paani,khana pani,khanaval,khanavali,khawa dawa,lunch at,lunch at hotel,lunch home,lunch in hotel,lunch with,main course,movie dinner,office dinner,office lunch,oonu,oota,pet pooja,pet puja,poli bhaji,resort dinner,resort food,resort lunch,room service,saapadu,sadhya,sadya,saravana bhavan,table booking,team dinner,team lunch,thattukada,train dinner,train food,train lunch,trek food,trip food,udupi hotel,veg hotel,villa food,virundhu,water park food,water park lunch,खाना पानी,ढाबा,സദ്യ
~medical 2:health,sick,vaidyam,बीमार
~medical 3:ilaaj,ilaj,infection,treatment
~morning 1:thindi
~morning 2:bf,bfast,breakfast,brekkie,brekky,brkfst,brunch,jalakhia,upahara,ناشتہ,नाश्ता,জলখাবার,নাস্তা,ਨਾਸ਼ਤਾ,டிபன்,టిఫిన్,ತಿಂಡಿ
~morning 3:break fast,breakfast at,breakfast at hotel,hotel breakfast,jolkhabar,nashta,train breakfast,ଜଳଖିଆ,ಉಪಹಾರ
~party 1:bridal shower,catch up,chill,christmas party,college friend,diwali party,holi party,house warming,jashn,new year party,school friend
~party 2:club house,clubhouse,fresher,function,hangout,meetup,party,venue,पार्टी
~party 3:aghosham,bachelorette,banquet,get together,hall booking,hall rent,halloween,house party,kitty party,night out,pool party,reunion,tent house
~ride 1:drop,pick up,pickup,return
~ride 2:cb,conveyance,fare,ride,to and fro,to station,transport,transportation,up and down
~ride 3:airbnb to,back to,beach to,bus stand to,college to,commute,home to,home to office,hospital to,hostel to,hotel to,hotel to station,house to,local travel,mall to,office to,office to home,office travel,resort to,school to,station to,station to home,station to hotel,temple to,travel to office
~shop 1:brand,item,new,purchase,second hand,shop,stuff,thing
~shop 2:anjuna market,chandni chowk,flea market,flea mkt,haul,marketplace,night market,shopping,street market
~shop 3:birthday shopping,diwali shopping,handicraft,mega mart,miniso,shoppers stop
~sip 2:beverage
~sip 3:cool drink,cooldrink,kombucha
~snack 2:appetizer,khau,munchies,palaharam,refreshment,snack,snak,snakes,snaks,tapas,wafer,નાસ્તો
~snack 3:56 dukan,aloo chaat,aloo chat,bhel,bhelpuri,bus snack,chaat,chappan dukan,chirutindi,churumuri,dahi papdi,dahi puri,dhokla,farali,farsan,flight snack,flight snacks,food truck,fuchka,gas station snack,haldiram,handvo,house party snack,jhal muri,jhalmuri,khaman,khandvi,khau gali,locho,masala puri,mukhwas,muthiya,namkeen,nashta paani,nashta pani,nasto,office snack,paani poori,phuchka,sev puri,sevpuri,snacks at,snacks for,snacks for train,street food,thinpandam,train snack,train snacks,trek snack,पाणी पुरी,पानी पुरी,पानी पूरी,ফুচকা,പലഹാരം
~sport 1:ball,ground
~sport 2:aatalu,coach,khel,khela,sport,vilayattu,کھیل,खेल,खेळ,খেলা,ਖੇਡ,રમત,ଖେଳ,விளையாட்டு,ఆట,ಆಟ,കളി
~sport 3:playo
~sport 3 shopping:decathlon
~stay 1:dharamshala,nights
~stay 2:kstdc,mtdc,service apartment,stay
~stay 3:acco,accom,accomadation,accommodation,airbnb,bed and breakfast,homestay,lodging,staycation,villa
~study 1:academy,class,institute,lesson
~study 2:education,padhai,study,training,workshop
~study 3:aakash institute,allen,byju,byjus,chaduvu,fiitjee,kota,padippu,porashona,seminar,tuition,tution,tutions,unacademy,vedantu
~sweet 1:sweet
~sweet 2:dessert,meetha,sweet dish,मीठा
~sweet 3:baklava,kunafa
~travel 1:booking,holiday,journey,new jersey,package,sahal,tour,travel,travelling,trip
~travel 2:birthday trip,business trip,college trip,expedia,family trip,getaway,ghoomna,ghumna,ghumne,ghurte,goibibo,honeymoon,makemytrip,mmt,musafiri,office trip,payanam,pravas,prayanam,safar,school trip,team trip,thomas cook,tours and travels,travel allowance,travel expense,trip advance,trip balance,trip contribution,trip expense,trip fund,trip money,trip payment,vacation,vacay,wedding trip,yatra,سفر,घूमना,ट्रिप,प्रवास,यात्रा,सफर,सफ़र,ਸਫਰ,ਸਫ਼ਰ,પ્રવાસ,મુસાફરી,ଯାତ୍ରା,ட்ரிப்,பயணம்,ట్రిప్,ప్రయాణం,యాత్ర,ಟ್ರಿಪ್,ട്രിപ്പ്,യാത്ര
~travel 2 education:offsite
~travel 3:holiday package,honey moon,honeymoon package,suttrula,tour package,trip package,veena world,सहल,ভ্রমণ,சுற்றுலா,ಪ್ರವಾಸ
~utility 1:march
~utility 2:house bill
~utility 3:utilities,utility
~veg 1:pariba,veg
~veg 2:kaddu,murungakkai,pumpkin,tarkari,vegetable,veggie,भाजी,তরকারি
~veg 3:bhaji market,bhajipala,drum stick,farmers market,kaaikari,kaikari,kaikari kadai,kooragayalu,kuragayalu,pachakkari,panipariba,pazhamudir,rythu bazar,sabji,sabji mandi,sabzi,sabzi mandi,sabziwala,sabziyan,shaak,shaak bhaji,shak bhaji,shobji,subji,vegetable shopping,vegetables,veggies,سبزی,भाजीपाला,सब्ज़ी,सब्जियाँ,सब्जियां,सब्जी,সবজি,ਸਬਜ਼ੀ,ਸਬਜੀ,શાક,શાકભાજી,ପନିପରିବା,ପରିବା,காய்கறி,కూరగాయ,కూరగాయలు,ತರಕಾರಿ,പച്ചക്കറി
~work 1:colleague,kaaj,kaam,kelasa,team,velai,work
~work 2:meeting,naukri,wfh''';
