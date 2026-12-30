#pragma once

#include <QByteArray>
#include <QMutex>

#include <atomic>
#include <string>

#include "SDL_compat.h"
#include <SDL_ttf.h>

namespace Overlay {

enum OverlayType {
    OverlayDebug,
    OverlayStatusUpdate,
    OverlayMax
};

class IOverlayRenderer
{
public:
    virtual ~IOverlayRenderer() = default;

    virtual void notifyOverlayUpdated(OverlayType type) = 0;
};

class OverlayManager
{
public:
    OverlayManager();
    ~OverlayManager();

    bool isOverlayEnabled(OverlayType type);
    std::string getOverlayText(OverlayType type);
    void updateOverlayText(OverlayType type, const char* text);
    void setOverlayState(OverlayType type, bool enabled);
    SDL_Color getOverlayColor(OverlayType type);
    int getOverlayFontSize(OverlayType type);
    SDL_Surface* getUpdatedOverlaySurface(OverlayType type);

    // Playlight: the in-stream menu borrows the bottom (status) overlay.
    // Takes ownership of the surface; nullptr gives the overlay back.
    void setMenuSurface(SDL_Surface* surface, const char* text);

    void setOverlayRenderer(IOverlayRenderer* renderer);

private:
    void notifyOverlayUpdatedLocked(OverlayType type);
    SDL_Surface* RenderTextOutlinedWrapped(TTF_Font* font, const char* text, SDL_Color textColor, SDL_Color outlineColor, int outlineWidth, int wrapWidth);

    struct {
        std::atomic<bool> enabled {false};
        int fontSize = 0;
        SDL_Color color = {};
        char text[1024] = {};

        TTF_Font* font = nullptr;
        SDL_Surface* surface = nullptr;
    } m_Overlays[OverlayMax];
    IOverlayRenderer* m_Renderer;
    QByteArray m_FontData;
    QMutex m_OverlayLock;
    bool m_MenuShown = false;
    bool m_StatusWasEnabled = false;
    char m_StatusText[1024] = {};
};

}
