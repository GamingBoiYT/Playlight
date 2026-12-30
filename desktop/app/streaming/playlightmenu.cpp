#include "playlightmenu.h"

#include "backend/nvhttp.h"
#include "session.h"
#include "input/input.h"
#include "settings/streamingpreferences.h"

#include <Limelight.h>

#include <QFont>
#include <QPainter>
#include <QPainterPath>
#include <QSvgRenderer>
#include <QThreadPool>

namespace {

const Sint32 HOLD_EVENT = 0x504C;
const Uint32 HOLD_MS = 600;

Uint32 holdElapsed(Uint32, void*)
{
    SDL_Event event = {};
    event.type = SDL_USEREVENT;
    event.user.code = HOLD_EVENT;
    SDL_PushEvent(&event);
    return 0;
}

QImage tintedIcon(const QString& name, const QColor& color, int size)
{
    QImage image(size, size, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    QSvgRenderer renderer(QStringLiteral(":/res/pl/icons/%1.svg").arg(name));
    QPainter painter(&image);
    renderer.render(&painter);
    painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
    painter.fillRect(image.rect(), color);
    painter.end();
    return image;
}

}

PlaylightMenu::PlaylightMenu(Session* session)
    : m_Session(session),
      m_Open(false),
      m_WasCaptured(false),
      m_Page(Main),
      m_Focus(0),
      m_StartHeld(false),
      m_BackHeld(false),
      m_StickMoved(false),
      m_HoldTimer(0),
      m_SurfaceTop(0)
{
    SDL_InitSubSystem(SDL_INIT_TIMER);
}

PlaylightMenu::~PlaylightMenu()
{
    cancelHold();
    SDL_QuitSubSystem(SDL_INIT_TIMER);
}

void PlaylightMenu::cancelHold()
{
    if (m_HoldTimer != 0) {
        SDL_RemoveTimer(m_HoldTimer);
        m_HoldTimer = 0;
    }
}

bool PlaylightMenu::handleEvent(const SDL_Event& event)
{
    if (event.type == SDL_USEREVENT && event.user.code == HOLD_EVENT) {
        m_HoldTimer = 0;
        if (!m_Open && m_StartHeld && m_BackHeld) {
            open();
        }
        return true;
    }

    if (event.type == SDL_CONTROLLERBUTTONDOWN || event.type == SDL_CONTROLLERBUTTONUP) {
        bool down = event.type == SDL_CONTROLLERBUTTONDOWN;
        if (event.cbutton.button == SDL_CONTROLLER_BUTTON_START) {
            m_StartHeld = down;
        }
        else if (event.cbutton.button == SDL_CONTROLLER_BUTTON_BACK) {
            m_BackHeld = down;
        }

        // Start + Select (without the shoulder buttons, which mean "quit") held opens the menu
        SDL_GameController* pad = SDL_GameControllerFromInstanceID(event.cbutton.which);
        bool shoulders = pad != nullptr &&
                (SDL_GameControllerGetButton(pad, SDL_CONTROLLER_BUTTON_LEFTSHOULDER) ||
                 SDL_GameControllerGetButton(pad, SDL_CONTROLLER_BUTTON_RIGHTSHOULDER));
        if (!m_Open && m_StartHeld && m_BackHeld && !shoulders) {
            if (m_HoldTimer == 0) {
                m_HoldTimer = SDL_AddTimer(HOLD_MS, holdElapsed, nullptr);
            }
        }
        else {
            cancelHold();
        }
    }

    if (!m_Open) {
        if (event.type == SDL_KEYDOWN && event.key.keysym.scancode == SDL_SCANCODE_M &&
                (event.key.keysym.mod & KMOD_CTRL) && (event.key.keysym.mod & KMOD_ALT) &&
                (event.key.keysym.mod & KMOD_SHIFT)) {
            open();
            return true;
        }
        return false;
    }

    switch (event.type) {
    case SDL_KEYDOWN:
        switch (event.key.keysym.sym) {
        case SDLK_LEFT:
        case SDLK_UP:
            move(-1);
            break;
        case SDLK_RIGHT:
        case SDLK_DOWN:
        case SDLK_TAB:
            move(1);
            break;
        case SDLK_RETURN:
        case SDLK_KP_ENTER:
        case SDLK_SPACE:
            activate(m_Focus);
            break;
        case SDLK_ESCAPE:
        case SDLK_BACKSPACE:
            if (m_Page == Main) close();
            else showPage(Main, 0);
            break;
        }
        return true;

    case SDL_CONTROLLERBUTTONDOWN:
        switch (event.cbutton.button) {
        case SDL_CONTROLLER_BUTTON_DPAD_LEFT:
        case SDL_CONTROLLER_BUTTON_DPAD_UP:
            move(-1);
            break;
        case SDL_CONTROLLER_BUTTON_DPAD_RIGHT:
        case SDL_CONTROLLER_BUTTON_DPAD_DOWN:
            move(1);
            break;
        case SDL_CONTROLLER_BUTTON_A:
            activate(m_Focus);
            break;
        case SDL_CONTROLLER_BUTTON_B:
            if (m_Page == Main) close();
            else showPage(Main, 0);
            break;
        }
        return true;

    case SDL_CONTROLLERAXISMOTION:
        if (event.caxis.axis == SDL_CONTROLLER_AXIS_LEFTX) {
            if (!m_StickMoved && SDL_abs(event.caxis.value) > 20000) {
                m_StickMoved = true;
                move(event.caxis.value > 0 ? 1 : -1);
            }
            else if (SDL_abs(event.caxis.value) < 8000) {
                m_StickMoved = false;
            }
        }
        return true;

    case SDL_MOUSEMOTION: {
        int index = itemAt(event.motion.x, event.motion.y);
        if (index >= 0 && index != m_Focus) {
            m_Focus = index;
            draw();
        }
        return true;
    }

    case SDL_MOUSEBUTTONUP: {
        int index = itemAt(event.button.x, event.button.y);
        if (event.button.button == SDL_BUTTON_LEFT && index >= 0) {
            activate(index);
        }
        else if (event.button.button == SDL_BUTTON_RIGHT) {
            close();
        }
        return true;
    }

    case SDL_KEYUP:
    case SDL_CONTROLLERBUTTONUP:
    case SDL_MOUSEBUTTONDOWN:
    case SDL_MOUSEWHEEL:
    case SDL_FINGERDOWN:
    case SDL_FINGERMOTION:
    case SDL_FINGERUP:
        return true;

    default:
        return false;
    }
}

void PlaylightMenu::open()
{
    SdlInputHandler* input = m_Session->m_InputHandler;
    if (input == nullptr || m_Open) {
        return;
    }

    m_Open = true;
    m_WasCaptured = input->isCaptureActive();

    // Let go of everything so nothing stays held on the host
    input->raiseAllKeys();
    input->releaseAllGamepads();
    input->setCaptureActive(false);

    showPage(Main, -1);
}

void PlaylightMenu::close()
{
    if (!m_Open) {
        return;
    }

    m_Open = false;
    m_Items.clear();
    m_Session->getOverlayManager().setMenuSurface(nullptr, nullptr);

    if (m_WasCaptured && m_Session->m_InputHandler != nullptr) {
        m_Session->m_InputHandler->setCaptureActive(true);
    }
}

void PlaylightMenu::showPage(Page page, int focus)
{
    StreamingPreferences* prefs = m_Session->m_Preferences;
    m_Page = page;
    m_Items.clear();

    auto add = [this](const QString& icon, const QString& label, const QString& sub,
                      std::function<void()> action, bool wide = false, bool danger = false) {
        m_Items.append({icon, label, sub, wide, danger, action, QRect()});
    };

    switch (page) {
    case Main: {
        bool stats = m_Session->getOverlayManager().isOverlayEnabled(Overlay::OverlayDebug);
        add("chart_bar", "Overlay", stats ? "On" : "Off", [this, stats]() {
            m_Session->getOverlayManager().setOverlayState(Overlay::OverlayDebug, !stats);
            showPage(Main, 0);
        });
        add("monitor", "Full screen", "Toggle", [this]() {
            close();
            m_Session->toggleFullscreen();
        });
        add("play", "Return to stream", "", [this]() { close(); }, true);
        add("image", "Picture", QString("%1 Mbps").arg(prefs->bitrateKbps / 1000),
            [this]() { showPage(Bitrate, 0); });
        add("command", "Shortcuts", "", [this]() { showPage(Shortcuts, 0); });
        add("sign_out", "Leave", "Keep game on", [this]() {
            close();
            SDL_Event quit = {};
            quit.type = SDL_QUIT;
            SDL_PushEvent(&quit);
        });
        add("power", "Quit game", "", [this]() { showPage(Quit, 1); }, false, true);
        if (focus < 0) {
            focus = 2;
        }
        break;
    }

    case Bitrate:
        add("caret_left", "Back", "", [this]() { showPage(Main, 3); });
        for (int mbps : {10, 20, 40, 60, 80, 100, 150}) {
            add("gauge", QString("%1 Mbps").arg(mbps), prefs->bitrateKbps / 1000 == mbps ? "Current" : "",
                [this, mbps]() {
                    applyBitrate(mbps * 1000);
                    showPage(Main, 3);
                });
        }
        break;

    case Shortcuts:
        add("caret_left", "Back", "", [this]() { showPage(Main, 4); });
        add("squares_four", "Alt + Tab", "Switch", [this]() { sendShortcut({0xA4, 0x09}); });
        add("x", "Alt + F4", "Close", [this]() { sendShortcut({0xA4, 0x73}); });
        add("monitor", "Win + D", "Desktop", [this]() { sendShortcut({0x5B, 0x44}); });
        add("command", "Windows", "Key", [this]() { sendShortcut({0x5B}); });
        add("keyboard", "Esc", "Key", [this]() { sendShortcut({0x1B}); });
        break;

    case Quit:
        add("caret_left", "Keep playing", "", [this]() { showPage(Main, 6); }, true);
        add("power", "Quit game", "Unsaved is lost", [this]() {
            m_Session->m_QuitHostRequested = true;
            close();
            SDL_Event quit = {};
            quit.type = SDL_QUIT;
            SDL_PushEvent(&quit);
        }, true, true);
        focus = 0;
        break;
    }

    m_Focus = qBound(0, focus, m_Items.size() - 1);
    draw();
}

void PlaylightMenu::move(int step)
{
    if (m_Items.isEmpty()) {
        return;
    }
    m_Focus = qBound(0, m_Focus + step, m_Items.size() - 1);
    draw();
}

void PlaylightMenu::activate(int index)
{
    if (index >= 0 && index < m_Items.size()) {
        // Copy first: the action may rebuild the list
        std::function<void()> action = m_Items[index].action;
        action();
    }
}

void PlaylightMenu::draw()
{
    if (!m_Open) {
        return;
    }

    int width = 0, height = 0;
#if SDL_VERSION_ATLEAST(2, 26, 0)
    SDL_GetWindowSizeInPixels(m_Session->m_Window, &width, &height);
#else
    SDL_GetWindowSize(m_Session->m_Window, &width, &height);
#endif
    if (width <= 0 || height <= 0) {
        return;
    }

    // Designed for 1920 x 1080 and scaled to the window, never wider than it
    qreal design = 32;
    for (const Item& item : std::as_const(m_Items)) {
        design += (item.wide ? 232 : 176) + 8;
    }
    qreal scale = qMin(qMin(width / 1920.0, height / 1080.0) * 1.1, width / (design + 32));
    auto px = [scale](qreal v) { return qRound(v * scale); };

    int surfaceHeight = px(144 + 32 + 96);
    QImage image(width, surfaceHeight, QImage::Format_ARGB32);
    image.fill(Qt::transparent);

    QPainter p(&image);
    p.setRenderHint(QPainter::Antialiasing);
    p.setRenderHint(QPainter::TextAntialiasing);

    int barWidth = px(design - 8);
    QRect bar((width - barWidth) / 2, px(32), barWidth, px(176));
    p.setPen(Qt::NoPen);
    for (int i = 6; i >= 1; i--) {
        p.setBrush(QColor(0, 0, 0, 12));
        p.drawRoundedRect(bar.adjusted(-px(i * 2), -px(i * 2) + px(8), px(i * 2), px(i * 2) + px(8)),
                          px(28 + i * 2), px(28 + i * 2));
    }
    p.setBrush(QColor(0x2a, 0x2a, 0x2c));
    p.drawRoundedRect(bar, px(28), px(28));

    int x = bar.left() + px(16);
    for (int i = 0; i < m_Items.size(); i++) {
        Item& item = m_Items[i];
        item.rect = QRect(x, bar.top() + px(16), px(item.wide ? 232 : 176), px(144));
        x = item.rect.right() + 1 + px(8);

        bool focused = i == m_Focus;
        QColor main = item.danger ? QColor(0xff, 0x7b, 0x74) : QColor(0xf5, 0xf5, 0xf7);
        QColor muted(0xae, 0xae, 0xb2);
        if (focused) {
            p.setBrush(QColor(0xf5, 0xf5, 0xf7));
            p.drawRoundedRect(item.rect, px(18), px(18));
            main = muted = QColor(0x15, 0x17, 0x1c);
        }

        int icon = px(40);
        p.drawImage(item.rect.center().x() - icon / 2, item.rect.top() + px(26), tintedIcon(item.icon, main, icon));

        QFont font(QStringLiteral("Inter"));
        font.setPixelSize(qMax(1, px(23)));
        font.setWeight(focused ? QFont::DemiBold : QFont::Medium);
        p.setFont(font);
        p.setPen(main);
        p.drawText(QRect(item.rect.left(), item.rect.top() + px(78), item.rect.width(), px(32)),
                   Qt::AlignCenter, item.label);
        font.setPixelSize(qMax(1, px(20)));
        font.setWeight(QFont::Medium);
        p.setFont(font);
        p.setPen(muted);
        p.drawText(QRect(item.rect.left(), item.rect.top() + px(108), item.rect.width(), px(28)),
                   Qt::AlignCenter, item.sub);
        p.setPen(Qt::NoPen);
    }
    p.end();

    m_SurfaceTop = height - surfaceHeight;

    SDL_Surface* surface = SDL_CreateRGBSurfaceWithFormat(0, image.width(), image.height(), 32,
                                                          SDL_PIXELFORMAT_ARGB8888);
    if (surface == nullptr) {
        return;
    }
    for (int row = 0; row < image.height(); row++) {
        memcpy(static_cast<uint8_t*>(surface->pixels) + row * surface->pitch,
               image.constScanLine(row), image.width() * 4);
    }

    // Some renderers can only show text, so describe the menu in words too
    QString text = "Playlight menu (arrows, Enter, Esc)\n";
    for (int i = 0; i < m_Items.size(); i++) {
        text += (i == m_Focus ? "[" + m_Items[i].label + "]" : m_Items[i].label) + "  ";
    }
    m_Session->getOverlayManager().setMenuSurface(surface, text.toUtf8().constData());
}

int PlaylightMenu::itemAt(int windowX, int windowY) const
{
    int logicalWidth = 0, logicalHeight = 0, width = 0, height = 0;
    SDL_GetWindowSize(m_Session->m_Window, &logicalWidth, &logicalHeight);
#if SDL_VERSION_ATLEAST(2, 26, 0)
    SDL_GetWindowSizeInPixels(m_Session->m_Window, &width, &height);
#else
    width = logicalWidth;
    height = logicalHeight;
#endif
    if (logicalWidth <= 0 || logicalHeight <= 0) {
        return -1;
    }

    QPoint point(windowX * width / logicalWidth, windowY * height / logicalHeight - m_SurfaceTop);
    for (int i = 0; i < m_Items.size(); i++) {
        if (m_Items[i].rect.contains(point)) {
            return i;
        }
    }
    return -1;
}

void PlaylightMenu::applyBitrate(int kbps)
{
    m_Session->m_Preferences->bitrateKbps = kbps;
    m_Session->m_Preferences->save();
    emit m_Session->m_Preferences->bitrateChanged();

    // Vibepollo changes it live; other hosts use it from the next stream
    QSharedPointer<NvComputer> computer = m_Session->m_Computer;
    QThreadPool::globalInstance()->start([computer, kbps]() {
        try {
            NvHTTP http(computer.data());
            QString xml = http.openConnectionToString(http.m_BaseUrlHttps, "bitrate",
                                                      "bitrate=" + QString::number(kbps), 5000);
            NvHTTP::verifyResponseStatus(xml);
        }
        catch (const std::exception&) {
            SDL_LogWarn(SDL_LOG_CATEGORY_APPLICATION, "Live bitrate change not supported by this host");
        }
        catch (...) {
            SDL_LogWarn(SDL_LOG_CATEGORY_APPLICATION, "Live bitrate change not supported by this host");
        }
    });
}

void PlaylightMenu::sendShortcut(const QVector<short>& keys)
{
    close();

    auto modifier = [](short key) -> char {
        if (key == 0xA4) return MODIFIER_ALT;
        if (key == 0x5B) return MODIFIER_META;
        return 0;
    };

    char held = 0;
    for (short key : keys) {
        held |= modifier(key);
        LiSendKeyboardEvent(0x8000 | key, KEY_ACTION_DOWN, held);
    }
    for (int i = keys.size() - 1; i >= 0; i--) {
        held &= ~modifier(keys[i]);
        LiSendKeyboardEvent(0x8000 | keys[i], KEY_ACTION_UP, held);
    }
}
