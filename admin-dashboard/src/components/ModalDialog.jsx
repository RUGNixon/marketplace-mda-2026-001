import { useEffect, useId, useRef } from 'react'
import { X } from 'lucide-react'

function isPointerOutside(event, dialog) {
  const rect = dialog.getBoundingClientRect()
  return (
    event.clientX < rect.left ||
    event.clientX > rect.right ||
    event.clientY < rect.top ||
    event.clientY > rect.bottom
  )
}

export function ModalDialog({
  open,
  onClose,
  title,
  wide = false,
  closedby = 'any',
  children,
  footer,
}) {
  const dialogRef = useRef(null)
  const titleId = useId()
  const pressedOutsideRef = useRef(false)

  useEffect(() => {
    const dialog = dialogRef.current
    if (!dialog) return

    if (open && !dialog.open) {
      dialog.showModal()
    } else if (!open && dialog.open) {
      dialog.close()
    }
  }, [open])

  useEffect(() => {
    const dialog = dialogRef.current
    if (!dialog) return

    const handleClose = () => {
      dialog.returnValue = ''
      onClose?.()
    }

    dialog.addEventListener('close', handleClose)
    return () => dialog.removeEventListener('close', handleClose)
  }, [onClose])

  // Fallback for browsers without native closedby="any" (e.g., Safari)
  const handlePointerDown = (e) => {
    if (closedby !== 'any' || !dialogRef.current || 'closedBy' in HTMLDialogElement.prototype) {
      return
    }
    pressedOutsideRef.current = isPointerOutside(e, dialogRef.current)
  }

  const handlePointerUp = (e) => {
    if (closedby !== 'any' || !dialogRef.current || 'closedBy' in HTMLDialogElement.prototype) {
      return
    }
    if (pressedOutsideRef.current && isPointerOutside(e, dialogRef.current)) {
      dialogRef.current.close()
    }
    pressedOutsideRef.current = false
  }

  return (
    <dialog
      ref={dialogRef}
      className={`admin-dialog ${wide ? 'admin-dialog--wide' : ''}`}
      aria-labelledby={titleId}
      closedby={closedby}
      onPointerDown={handlePointerDown}
      onPointerUp={handlePointerUp}
    >
      <div className="dialog-header">
        <h1 id={titleId}>{title}</h1>
        <button
          type="button"
          className="btn btn-ghost btn-sm"
          aria-label="Close dialog"
          onClick={() => dialogRef.current?.close()}
        >
          <X size={18} aria-hidden="true" />
        </button>
      </div>
      <div className="dialog-body">{children}</div>
      {footer ? <div className="dialog-footer">{footer}</div> : null}
    </dialog>
  )
}

