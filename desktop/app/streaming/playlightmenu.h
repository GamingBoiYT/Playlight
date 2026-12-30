#pragma once

#include "SDL_compat.h"

#include <QImage>
#include <QRect>
#include <QString>
#include <QVector>

#include <functional>

class Session;

// The Playlight in-stream menu. It is drawn onto the video through the overlay
// system and takes keyboard, mouse and controller input while open.
// Open with Ctrl+Alt+Shift+M, or by holding Start + Select on a controller.
class PlaylightMenu
{
public:
    explicit PlaylightMenu(Session* session);
    ~PlaylightMenu();

    // Returns true when the event belongs to the menu and must not reach the host
    bool handleEvent(const SDL_Event& event);

private:
    enum Page { Main, Bitrate, Shortcuts, Quit };

    struct Item {
        QString icon;
        QString label;
        QString sub;
        bool wide;
        bool danger;
        std::function<void()> action;
        QRect rect;
    };

    void open();
    void close();
    void showPage(Page page, int focus);
    void draw();
    void activate(int index);
    void move(int step);
    void cancelHold();
    int itemAt(int windowX, int windowY) const;

    void applyBitrate(int kbps);
    void sendShortcut(const QVector<short>& keys);

    Session* m_Session;
    bool m_Open;
    bool m_WasCaptured;
    Page m_Page;
    int m_Focus;
    QVector<Item> m_Items;
    bool m_StartHeld;
    bool m_BackHeld;
    bool m_StickMoved;
    SDL_TimerID m_HoldTimer;
    int m_SurfaceTop;
};
