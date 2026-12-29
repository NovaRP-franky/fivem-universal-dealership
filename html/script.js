const $ = id => document.getElementById(id);
let vehicles = [], money = 0, testDrive = true, isAdmin = false;
let category = 'All', editing = null, adminMode = false, toastTimer;

const fmt = n => '$' + Number(n).toLocaleString();
const post = (name, data = {}) =>
    fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(data) })
        .then(r => r.json()).catch(() => null);

function say(text, ok = false) {
    const el = $('msg');
    clearTimeout(toastTimer);
    if (!text) return el.classList.remove('show');
    el.textContent = text;
    el.className = 'show' + (ok ? ' ok' : '');
    toastTimer = setTimeout(() => el.classList.remove('show'), 3500);
}

function btn(cls, text, onclick) {
    const b = document.createElement('button');
    b.className = cls; b.textContent = text; b.onclick = onclick;
    return b;
}

function el(tag, cls, text) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined) e.textContent = text;
    return e;
}

const ICONS = { Compacts: '🚗', Sedans: '🚘', Sports: '🏁', Super: '⚡', SUVs: '🚙', Muscle: '💪', Bikes: '🏍', Offroad: '🛻', Vans: '🚐' };

function renderTabs() {
    const counts = {};
    vehicles.forEach(v => counts[v.category] = (counts[v.category] || 0) + 1);
    const cats = ['All', ...Object.keys(counts).sort()];
    if (!cats.includes(category)) category = 'All';
    $('tabs').innerHTML = '';
    cats.forEach(c => {
        const t = el('div', 'tab' + (c === category ? ' active' : ''));
        t.append(el('span', 'ico', c === 'All' ? '🏁' : (ICONS[c] || '🚗')), el('span', '', c),
                 el('small', '', c === 'All' ? vehicles.length : counts[c]));
        t.onclick = () => { category = c; renderShop(); };
        $('tabs').appendChild(t);
    });
}

function openConfirm(v) {
    const th = thumb(v);
    $('mThumb').replaceChildren(...th.childNodes);
    $('mName').textContent = v.label;
    $('mPrice').textContent = fmt(v.price);
    $('mBal').textContent = fmt(money);
    $('mAfter').textContent = fmt(money - v.price);
    $('mConfirm').onclick = () => {
        $('mConfirm').disabled = true;
        post('buy', { model: v.model });
        $('modal').classList.add('hidden');
        $('mConfirm').disabled = false;
    };
    $('modal').classList.remove('hidden');
}
$('mCancel').onclick = () => $('modal').classList.add('hidden');

function thumb(v) {
    const t = el('div', 'thumb');
    t.appendChild(el('span', 'badge', v.category));
    const img = new Image();
    img.alt = v.label;
    img.src = `https://docs.fivem.net/vehicles/${encodeURIComponent(v.model)}.webp`;
    img.onerror = () => { img.remove(); t.appendChild(el('span', '', '🚗')); };
    t.appendChild(img);
    return t;
}

function renderShop() {
    $('money').textContent = fmt(money);
    renderTabs();
    const q = $('search').value.trim().toLowerCase();
    let items = vehicles.filter(v =>
        (category === 'All' || v.category === category) &&
        (!q || v.label.toLowerCase().includes(q) || v.model.toLowerCase().includes(q)));
    const sort = $('sort').value;
    items.sort((a, b) => sort === 'low' ? a.price - b.price : sort === 'high' ? b.price - a.price : a.label.localeCompare(b.label));

    $('list').innerHTML = '';
    $('empty').classList.toggle('hidden', items.length > 0);
    items.forEach((v, i) => {
        const card = el('div', 'card' + (money < v.price ? ' locked' : ''));
        card.style.setProperty('--i', Math.min(i, 12));
        const info = el('div', 'info');
        const actions = el('div', 'actions');
        const buy = btn('primary', 'Buy', () => openConfirm(v));
        buy.disabled = money < v.price;
        if (buy.disabled) buy.title = 'Not enough money';
        actions.appendChild(buy);
        if (testDrive) actions.appendChild(btn('ghost', 'Test drive', () => post('testDrive', { model: v.model })));
        info.append(el('div', 'name', v.label), el('div', 'price' + (money < v.price ? ' cant' : ''), fmt(v.price)), actions);
        card.append(thumb(v), info);
        $('list').appendChild(card);
    });
}

function renderAdmin() {
    $('cats').innerHTML = '';
    [...new Set(vehicles.map(v => v.category))].forEach(c => {
        const o = document.createElement('option'); o.value = c; $('cats').appendChild(o);
    });
    $('adminList').innerHTML = '';
    vehicles.forEach(v => {
        const row = el('div', 'arow');
        const meta = el('div', 'meta');
        meta.append(el('b', '', v.label), el('small', '', `${v.model} · ${v.category}`));
        row.append(meta, el('span', 'p', fmt(v.price)),
            btn('ghost', 'Edit', () => fillForm(v)),
            btn('danger', 'Remove', () => post('adminRemove', { model: v.model })));
        $('adminList').appendChild(row);
    });
}

function fillForm(v) {
    editing = v ? v.model : null;
    $('fModel').value = v ? v.model : '';
    $('fLabel').value = v ? v.label : '';
    $('fCategory').value = v ? v.category : '';
    $('fPrice').value = v ? v.price : '';
    $('saveBtn').textContent = v ? 'Save changes' : 'Add vehicle';
}

function setMode(admin) {
    adminMode = admin;
    $('shop').classList.toggle('hidden', admin);
    $('admin').classList.toggle('hidden', !admin);
    $('filters').classList.toggle('hidden', admin);
    $('adminTitle').classList.toggle('hidden', !admin);
    $('tabs').classList.toggle('hidden', admin);
    $('modeBtn').textContent = admin ? '← Back to shop' : '⚙ Manage vehicles';
    say('');
    admin ? renderAdmin() : renderShop();
}

$('modeBtn').onclick = () => setMode(!adminMode);
$('closeBtn').onclick = () => post('close');
$('clearBtn').onclick = () => fillForm(null);
$('search').oninput = renderShop;
$('sort').onchange = renderShop;

$('currentBtn').onclick = async () => {
    const r = await post('adminCurrentVehicle');
    if (!r || !r.ok) return say('Sit in a vehicle first.');
    $('fModel').value = r.model;
    if (!$('fLabel').value) $('fLabel').value = r.label;
};

$('form').onsubmit = async e => {
    e.preventDefault();
    const r = await post('adminSave', {
        originalModel: editing,
        model: $('fModel').value,
        label: $('fLabel').value,
        category: $('fCategory').value,
        price: Number($('fPrice').value),
    });
    if (r && !r.ok) say(r.message);
};

function applyBranding(b = {}) {
    const root = document.documentElement.style;
    if (b.accent) root.setProperty('--accent', b.accent);
    if (b.accent2) root.setProperty('--accent-2', b.accent2);
    const logo = $('logo');
    logo.innerHTML = '';
    logo.classList.remove('has-img');
    const fallback = () => { logo.classList.remove('has-img'); logo.textContent = b.icon || '🏎'; };
    if (b.logo) {
        const img = new Image();
        img.onload = () => { logo.classList.add('has-img'); logo.innerHTML = ''; logo.appendChild(img); };
        img.onerror = fallback;
        img.src = b.logo;
    } else fallback();
}

window.addEventListener('message', e => {
    const d = e.data;
    switch (d.action) {
        case 'open':
            vehicles = d.vehicles; money = d.money; testDrive = d.testDrive; isAdmin = d.isAdmin;
            category = 'All'; fillForm(null);
            $('search').value = '';
            $('title').textContent = d.label;
            applyBranding(d.branding);
            $('modeBtn').classList.toggle('hidden', !isAdmin);
            $('app').classList.remove('hidden');
            setMode(!!d.startInAdmin);
            break;
        case 'close':
            $('modal').classList.add('hidden');
            $('app').classList.add('hidden');
            break;
        case 'catalog':
            vehicles = d.vehicles;
            adminMode ? renderAdmin() : renderShop();
            break;
        case 'adminDone':
            fillForm(null); say(d.message, true);
            break;
        case 'result':
            say(d.message, d.ok);
            if (!d.ok) renderShop();
            break;
    }
});

document.addEventListener('keyup', e => { if (e.key === 'Escape') post('close'); });
